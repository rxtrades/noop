import XCTest
@testable import Strand

/// The Live HR banner must read the same battery and Effort the app shows. The reported bug: the banner said
/// "Charge 12%" (the day's recovery score) while the app showed the strap at 100%, and "Effort 0" (raw 0-100
/// integer) while the app showed Effort on the 0-21 axis.
final class LiveHRBannerStatsTests: XCTestCase {
    func testBatteryIsTheWhoopsOwnRoundedPercent() {
        XCTAssertEqual(LiveHRBannerStats.battery(activeIsWhoop: true, whoopPct: 100, ringPct: nil), 100)
        XCTAssertEqual(LiveHRBannerStats.battery(activeIsWhoop: true, whoopPct: 72.6, ringPct: 40), 73)
    }

    func testRingActiveNeverShowsTheWhoopsBattery() {
        XCTAssertEqual(LiveHRBannerStats.battery(activeIsWhoop: false, whoopPct: 100, ringPct: 41), 41)
        XCTAssertNil(LiveHRBannerStats.battery(activeIsWhoop: false, whoopPct: 100, ringPct: nil))
    }

    func testNoBatteryReadingMeansNoBatteryStat() {
        XCTAssertNil(LiveHRBannerStats.battery(activeIsWhoop: true, whoopPct: nil, ringPct: nil))
    }

    func testEffortMatchesTheAppOnBothScales() {
        // Stored 0-100: 2.4 is "0.5" on WHOOP's 0-21 axis (the banner used to say a flat "2", or "0" below 0.5).
        XCTAssertEqual(LiveHRBannerStats.effortLabel(strain: 2.4, scale: .whoop),
                       UnitFormatter.effortDisplay(2.4, scale: .whoop))
        XCTAssertEqual(LiveHRBannerStats.effortLabel(strain: 2.4, scale: .whoop), "0.5")
        XCTAssertEqual(LiveHRBannerStats.effortLabel(strain: 2.4, scale: .hundred), "2.4")
        XCTAssertNil(LiveHRBannerStats.effortLabel(strain: nil, scale: .whoop))
    }
}
