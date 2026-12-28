#if os(iOS)
import Foundation
import UserNotifications

/// Local reminders for What Matters actions and the 11:00 PM wind-down CTA.
enum WhoopleApexReminders {
    static func schedule(id: String, title: String, body: String, hour: Int, minute: Int) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            var comps = DateComponents()
            comps.hour = hour
            comps.minute = minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
            center.add(request, withCompletionHandler: nil)
        }
    }

    static func remindBedtime() {
        schedule(
            id: "whoople.apex.bedtime",
            title: "Be asleep by 11:30 PM",
            body: "Wind down now so recovery stays above 80 percent.",
            hour: 23,
            minute: 0
        )
        Task { @MainActor in
            WindDownNudge.setEnabled(true)
        }
    }

    static func setWindDownEleven() {
        schedule(
            id: "whoople.apex.winddown",
            title: "Wind-down",
            body: "Set 11:00 PM wind-down so you can be asleep by 11:30 PM.",
            hour: 23,
            minute: 0
        )
        Task { @MainActor in
            WindDownNudge.setEnabled(true)
        }
    }

    static func remindDinner() {
        schedule(
            id: "whoople.apex.dinner",
            title: "Keep dinner under 25g carbs and 5g sugar",
            body: "A lighter dinner keeps tonight's glucose curve flat.",
            hour: 18,
            minute: 30
        )
    }

    static func remindWalk() {
        schedule(
            id: "whoople.apex.walk",
            title: "Walk after dinner",
            body: "A 20-minute walk helps flatten the evening glucose curve.",
            hour: 19,
            minute: 30
        )
    }

    static func remindHydrate() {
        schedule(
            id: "whoople.apex.hydrate",
            title: "Hydrate before your first meal",
            body: "A glass of water on waking steadies morning pulse.",
            hour: 7,
            minute: 30
        )
    }
}
#endif
