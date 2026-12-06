import SwiftUI

enum AreteTab: String, CaseIterable { case today = "今日", schedule = "日程", ari = "AI 伙伴", habits = "习惯", archive = "档案"
    var icon: String {
        switch self {
        case .today: "sun.max"
        case .schedule: "calendar"
        case .ari: "leaf"
        case .habits: "leaf.circle"
        case .archive: "books.vertical"
        }
    }
}
enum Route: Hashable {
    case settings, sleep, review, morning, pool, fixed, focus(UUID?), intervention(String), edit(Date, UUID?), habit(UUID?), memories
}
@MainActor @Observable final class AppRouter {
    var tab = AreteTab.today
    var paths: [AreteTab: [Route]] = [:]
    var morningShown: Date?
    var splash = true
    func open(_ route: Route, in tab: AreteTab? = nil) {
        if let tab { self.tab = tab }
        paths[self.tab, default: []].append(route)
    }
    func morningIfNeeded(_ store: AppContainer) {
        guard store.data.preferences.onboarded, morningShown != store.today, store.plan(store.today).original == nil else { return }
        if let last = store.data.preferences.lastMorningPrompt, store.calendar.isDate(last, inSameDayAs: store.today) { return }
        guard store.attempt({ try store.commit { $0.preferences.lastMorningPrompt = store.today } }) else { return }
        morningShown = store.today
        open(.morning, in: .today)
    }
}
