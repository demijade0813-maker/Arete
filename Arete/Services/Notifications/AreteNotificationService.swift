import Foundation
import UserNotifications

struct Notice: Equatable, Identifiable {
    let id: String
    let date: Date
    let message: String
    let target: String
    var block: UUID? = nil
}
@MainActor protocol AreteNotifying {
    func refresh(_ journal: Journal, now: Date, calendar: Calendar)
    func authorize() async throws -> Bool
    func statusDescription() async -> String
}
enum NoticePlanner {
    static func notices(_ j: Journal, now: Date, calendar c: Calendar) -> [Notice] {
        let p = j.preferences
        guard p.reminders else { return [] }
        var list: [Notice] = []
        func add(_ key: String, _ date: Date, _ body: String, _ target: String, _ id: UUID? = nil) {
            if date > now { list.append(Notice(id: "arete." + key, date: date, message: body, target: target, block: id)) }
        }
        if let s = j.sessions.last(where: { $0.end == nil }), let start = s.segmentStart {
            add("focus." + s.id.uuidString, start.addingTimeInterval(s.target - s.accumulated), "这段专注时间到了，可以确认实际情况。", "focus")
        }
        guard !p.paused else { return list }
        for offset in 0..<14 {
            guard let d = c.date(byAdding: .day, value: offset, to: c.startOfDay(for: now)) else { continue }
            let stamp = String(Int(d.timeIntervalSince1970))
            func daily(_ kind: String, _ minute: Int, _ message: String, _ target: String) {
                if let time = c.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: d) {
                    add(kind + stamp, time, message, target)
                }
            }
            if p.morningReminder != false && !j.plans.contains(where: { c.isDate($0.day, inSameDayAs: d) && $0.original != nil }) {
                daily("morning", p.morning, "留一点时间，安排今天。", "morning")
            }
            if p.reviewReminder != false { daily("review", p.evening, "愿意回看一下今天吗？", "review") }
            if p.bedtimeReminder { daily("sleep", (p.bedtime + 1440 - (p.bedtimeLead ?? 30)) % 1440, "可以开始准备休息了。", "sleep") }
            if p.habitReminders {
                for habit in j.habits {
                    guard let v = habit.version(at: d), v.status == "启用", let minute = v.reminder,
                          v.weekday == 0 || v.weekday == c.component(.weekday, from: d),
                          !j.habitLogs.contains(where: { $0.habit == habit.id && c.isDate($0.day, inSameDayAs: d) && $0.value != "未记录" }) else { continue }
                    daily("habit." + habit.id.uuidString, minute, v.name, "habits")
                }
            }
        }
        for b in j.plans.flatMap(\.blocks) where b.reminder && b.state == .planned {
            let id = b.id.uuidString
            if p.before > 0 { add(id + ".before", b.start.addingTimeInterval(Double(-p.before * 60)), "即将开始 · " + b.title, "task", b.id) }
            if p.startReminder { add(id + ".start", b.start, b.title, "task", b.id) }
            if p.followUp > 0 && p.level >= 2 {
                let date = b.start.addingTimeInterval(Double(p.followUp * 60))
                if date < b.end { add(id + ".ask", date, "这项安排还合适吗？", "task", b.id) }
            }
        }
        return Array(list.sorted { ($0.date, $0.id) < ($1.date, $1.id) }.prefix(60))
    }
}
@MainActor final class NotificationService: AreteNotifying {
    private let center = UNUserNotificationCenter.current()
    private var desired: [Notice] = []
    private var revision = 0
    private var worker: Task<Void, Never>?
    func authorize() async throws -> Bool { try await center.requestAuthorization(options: [.alert, .sound]) }
    func statusDescription() async -> String {
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .ephemeral, .provisional: "已允许"
        case .denied: "系统已关闭；日程仍可使用"
        case .notDetermined: "尚未询问"
        @unknown default: "状态未知"
        }
    }
    func refresh(_ journal: Journal, now: Date, calendar: Calendar) {
        desired = NoticePlanner.notices(journal, now: now, calendar: calendar)
        revision += 1
        guard worker == nil else { return }
        worker = Task {
            repeat {
                let version = revision
                let snapshot = desired
                let status = await center.notificationSettings().authorizationStatus
                let allowed = [.authorized, .provisional, .ephemeral].contains(status)
                let required = allowed ? snapshot : []
                let pending = await center.pendingNotificationRequests()
                let ids = Set(required.map(\.id))
                let stale = pending.map(\.identifier).filter { $0.hasPrefix("arete.") && !ids.contains($0) }
                center.removePendingNotificationRequests(withIdentifiers: stale)
                for n in required {
                    if version != revision { break }
                    let content = UNMutableNotificationContent()
                    content.title = "Arete｜日臻"; content.body = n.message; content.sound = .default
                    content.categoryIdentifier = n.block == nil ? "ARETE_OPEN" : "ARETE_TASK"
                    content.userInfo = ["target": n.target, "block": n.block?.uuidString ?? ""]
                    var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(secondsFromGMT: 0)!
                    var parts = utc.dateComponents([.year,.month,.day,.hour,.minute,.second], from: n.date)
                    parts.timeZone = utc.timeZone
                    let request = UNNotificationRequest(identifier: n.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
                    do { try await center.add(request) } catch { NSLog("Arete notification could not be scheduled: %@", (error as NSError).domain) }
                }
                if version == revision { break }
            } while !Task.isCancelled
            worker = nil
        }
    }
}
extension AppContainer {
    func requestNotifications() async {
        do {
            let allowed = try await notifications.authorize()
            if !allowed { problem = "系统通知未获授权。日程和专注仍可使用，可在 iPhone 设置中打开通知。" }
            refreshNotifications()
        } catch { problem = error.localizedDescription }
    }
}
