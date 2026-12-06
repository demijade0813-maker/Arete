import UIKit
import UserNotifications

extension Notification.Name { static let areteRoute = Notification.Name("Arete.open") }
struct OpenEvent { var target: String; var action = ""; var block: UUID? }
@MainActor final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    private static var pending: [OpenEvent] = []
    static func queue(_ event: OpenEvent) { pending.append(event); NotificationCenter.default.post(name: .areteRoute, object: nil) }
    static func takePending() -> OpenEvent? { pending.isEmpty ? nil : pending.removeFirst() }
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let actions = [("start","开始"),("delay","按设置延迟"),("adjust","调整计划")].map {
            UNNotificationAction(identifier: $0.0, title: $0.1, options: [.foreground])
        }
        center.setNotificationCategories([UNNotificationCategory(identifier: "ARETE_TASK", actions: actions, intentIdentifiers: []),
                                         UNNotificationCategory(identifier: "ARETE_OPEN", actions: [], intentIdentifiers: [])])
        return true
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let event = OpenEvent(target: info["target"] as? String ?? "", action: response.actionIdentifier, block: UUID(uuidString: info["block"] as? String ?? ""))
        await MainActor.run { Self.queue(event) }
    }
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}
extension AppContainer {
    func handle(_ event: OpenEvent, router: AppRouter) {
        switch event.target {
        case "morning": router.open(.morning, in: .today)
        case "review": router.open(.review, in: .today)
        case "sleep": router.open(.sleep, in: .today)
        case "habits": router.tab = .habits
        case "focus": router.open(.focus(nil), in: .today)
        case "task":
            guard let plan = data.plans.first(where: { $0.blocks.contains { $0.id == event.block } }),
                  var block = plan.blocks.first(where: { $0.id == event.block }), block.state.active else { router.tab = .schedule; return }
            if event.action == "start" {
                if currentFocus == nil { _ = attempt { try startFocus(minutes: max(1, min(240, Int(block.end.timeIntervalSince(block.start) / 60))), block: block.id) } }
                router.open(.focus(block.id), in: .today)
            } else {
                if event.action == "delay" && !block.locked {
                    let duration = block.end.timeIntervalSince(block.start)
                    block.start = max(block.start, clock.now).addingTimeInterval(Double(data.preferences.snoozeMinutes ?? 10) * 60)
                    block.end = block.start.addingTimeInterval(duration)
                    _ = attempt { try saveBlock(block, on: plan.day, confirmed: false) }
                }
                router.open(.edit(plan.day, block.id), in: .schedule)
            }
        default: router.tab = .today
        }
    }
}
