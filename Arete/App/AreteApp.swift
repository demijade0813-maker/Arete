import SwiftUI
import UIKit

@main @MainActor struct AreteApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @State private var router = AppRouter()
    var body: some Scene {
        WindowGroup {
            switch AppContainer.live {
            case .success(let store): AreteRoot().environment(store).environment(router)
            case .failure(let error): ContentUnavailableView("日臻无法打开本地档案", systemImage: "externaldrive.badge.questionmark", description: Text(error.localizedDescription))
            }
        }
    }
}

struct AreteRoot: View {
    @Environment(AppContainer.self) var store
    @Environment(AppRouter.self) var router
    @Environment(\.scenePhase) var phase
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var body: some View {
        @Bindable var router = router
        @Bindable var store = store
        Group {
            if router.splash { AreteBrandView() }
            else if !store.data.preferences.onboarded { OnboardingView() }
            else {
                TabView(selection: $router.tab) {
                    ForEach(AreteTab.allCases, id: \.self) { tab in
                        NavigationStack(path: Binding(get: { router.paths[tab] ?? [] }, set: { router.paths[tab] = $0 })) {
                            Group {
                                switch tab {
                                case .today: TodayView()
                                case .schedule: ScheduleView()
                                case .ari: CompanionView()
                                case .habits: HabitsView()
                                case .archive: ArchiveView()
                                }
                            }
                            .navigationDestination(for: Route.self) { destination($0) }
                        }.tabItem { Label(tab.rawValue, systemImage: tab.icon) }.tag(tab)
                    }
                }
            }
        }
        .tint(AreteTheme.accent)
        .environment(\.defaultMinListRowHeight, 44)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: router.splash)
        .task {
            try? await Task.sleep(for: .milliseconds(550))
            router.splash = false
            activate()
        }
        .onChange(of: store.data.preferences.onboarded) { _, _ in activate() }
        .onChange(of: phase) { _, new in if new == .active { activate() } }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in activate() }
        .onReceive(NotificationCenter.default.publisher(for: .areteRoute)) { _ in dispatchPending() }
        .alert("日臻", isPresented: Binding(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } })) {
            Button("知道了") { store.problem = nil }
        } message: { Text(store.problem ?? "") }
    }
    private func activate() {
        guard !router.splash else { return }
        router.morningIfNeeded(store)
        store.refreshNotifications()
        dispatchPending()
    }
    private func dispatchPending() {
        guard !router.splash, store.data.preferences.onboarded else { return }
        while let event = AppDelegate.takePending() { store.handle(event, router: router) }
    }
    @ViewBuilder func destination(_ route: Route) -> some View {
        switch route {
        case .settings: SettingsView()
        case .sleep: SleepView()
        case .review: DailyReviewView()
        case .morning: MorningPlanningView()
        case .pool: PoolView()
        case .fixed: FixedView()
        case .focus(let id): FocusView(blockID: id)
        case .intervention(let text): InterventionView(trigger: text)
        case .edit(let date, let id): BlockEditor(date: date, id: id)
        case .habit(let id): HabitEditor(id: id)
        case .memories: MemoriesView()
        }
    }
}
