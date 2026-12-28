import Foundation
import Combine
import WhoopStore
import OuraProtocol

/// App-layer driver for the "Sync ring now" session (the pure decision table is `OuraRingSyncMachine`).
///
/// It makes the Oura ring the single active live source for a short, bounded window, lets the ring drain its
/// history, then hands the live link back to whatever was active before (normally the WHOOP). It owns only
/// the side effects: registry writes, timers, observing the ring source, and a persisted restore marker.
///
/// Safety net: the id to hand back to is written to `UserDefaults` BEFORE the switch and cleared only once
/// the registry confirms the original device is active again. If the app is killed or crashes mid-session,
/// `recoverInterruptedSession()` (run at launch) restores the original device.
@MainActor
final class OuraRingSyncController: ObservableObject {
    static let pendingRestoreKey = "noop.ouraSync.pendingRestoreDeviceId"

    @Published private(set) var isRunning = false
    @Published private(set) var statusText = ""
    /// True when the last finished session ended with the original device NOT confirmed active again.
    @Published private(set) var restoreFailed = false

    private var machine = OuraRingSyncMachine()
    private let registry: DeviceRegistry
    private let coordinator: SourceCoordinator
    private let defaults: UserDefaults
    private let log: (String) -> Void

    private var cancellables = Set<AnyCancellable>()
    private var ringCancellables = Set<AnyCancellable>()
    private var timers: [OuraRingSyncMachine.TimerKind: Task<Void, Never>] = [:]
    private var inbox: [OuraRingSyncMachine.Event] = []
    private var draining = false
    /// Drain count already on the source when a session starts (a ring that was already the active device).
    private var drainBaseline = 0

    init(registry: DeviceRegistry,
         coordinator: SourceCoordinator,
         defaults: UserDefaults = .standard,
         log: @escaping (String) -> Void) {
        self.registry = registry
        self.coordinator = coordinator
        self.defaults = defaults
        self.log = log

        registry.$activeDeviceId
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] id in self?.send(.activeDeviceChanged(id)) }
            .store(in: &cancellables)

        coordinator.$ouraSource
            .sink { [weak self] source in self?.bind(to: source) }
            .store(in: &cancellables)
    }

    /// The ring this session would sync: the first non-archived Oura device in the registry.
    var ringDevice: PairedDevice? {
        registry.devices.first { $0.sourceKind == .oura && $0.status != .archived }
    }

    /// Start a session. No-op while one is running or when no ring is paired.
    func start() {
        guard !machine.isRunning, let ring = ringDevice else { return }
        let original = registry.activeDeviceId
        if original != ring.id { defaults.set(original, forKey: Self.pendingRestoreKey) }
        log("Oura sync: starting (ring \(Self.short(ring.id)), handing back to \(Self.short(original)))")
        drainBaseline = coordinator.ouraSource?.drainFinishCount ?? 0
        send(.begin(ringId: ring.id, originalActiveId: original))
        if original == ring.id {
            // Already the active source: force a fresh connect so a new auth + history drain really happens
            // instead of waiting on the periodic fetch timer.
            coordinator.reconnectActiveRing()
        }
    }

    func cancel() { send(.cancel) }

    /// Launch-time safety net for a session the OS killed mid-flight.
    func recoverInterruptedSession() {
        guard !machine.isRunning, let id = defaults.string(forKey: Self.pendingRestoreKey) else { return }
        defer { defaults.removeObject(forKey: Self.pendingRestoreKey) }
        guard registry.activeDeviceId != id,
              registry.devices.contains(where: { $0.id == id && $0.status != .archived }) else { return }
        log("Oura sync: previous session was interrupted - restoring \(Self.short(id))")
        registry.setActive(id)
    }

    // MARK: - Event pump

    private func send(_ event: OuraRingSyncMachine.Event) {
        inbox.append(event)
        guard !draining else { return }
        draining = true
        defer { draining = false }
        while !inbox.isEmpty {
            let next = inbox.removeFirst()
            let commands = machine.handle(next)
            for command in commands { execute(command) }
            publish()
        }
    }

    private func execute(_ command: OuraRingSyncMachine.Command) {
        switch command {
        case .setActive(let id):
            registry.setActive(id)
            if registry.activeDeviceId == id {
                inbox.append(.activeDeviceChanged(id))
            } else if id == machine.ringId {
                log("Oura sync: registry did not switch to the ring")
                inbox.append(.ringSwitchFailed)
            }
        case .arm(let kind, let seconds):
            timers[kind]?.cancel()
            timers[kind] = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.send(.timerFired(kind))
            }
        case .disarm(let kind):
            timers[kind]?.cancel()
            timers[kind] = nil
        }
    }

    private func publish() {
        isRunning = machine.isRunning
        statusText = machine.statusText
        restoreFailed = machine.restoreFailed
        if machine.stage == .finished {
            if machine.restored { defaults.removeObject(forKey: Self.pendingRestoreKey) }
            log("Oura sync: finished (\(String(describing: machine.outcome)), restored=\(machine.restored), attempts=\(machine.restoreAttempts))")
        }
    }

    // MARK: - Ring observation

    private func bind(to source: OuraLiveSource?) {
        ringCancellables.removeAll()
        guard let source else { return }
        source.$linkPhase
            .sink { [weak self] phase in
                let mapped: OuraRingSyncMachine.LinkPhase
                switch phase {
                case .disconnected: mapped = .disconnected
                case .connecting: mapped = .connecting
                case .authenticating: mapped = .authenticating
                case .authenticated: mapped = .authenticated
                }
                self?.send(.ringLink(mapped))
            }
            .store(in: &ringCancellables)
        source.$needsPairing
            .compactMap { $0 }
            .sink { [weak self] why in self?.send(.ringNeedsPairing(why)) }
            .store(in: &ringCancellables)
        source.$drainFinishCount
            .filter { [weak self] in $0 > (self?.drainBaseline ?? 0) }
            .sink { [weak self, weak source] _ in
                self?.send(.ringDrainFinished(completed: source?.lastDrainCompleted ?? false))
            }
            .store(in: &ringCancellables)
    }

    private static func short(_ id: String) -> String { String(id.prefix(12)) }
}
