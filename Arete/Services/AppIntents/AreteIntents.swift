import AppIntents

struct BedtimeIntent: AppIntent {
    static var title: LocalizedStringResource = "日臻 · 记录准备睡觉"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        try AppContainer.live.get().markSleep("准备睡觉", source: "快捷指令")
        return .result()
    }
}
struct WakeIntent: AppIntent {
    static var title: LocalizedStringResource = "日臻 · 记录起床参考"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        try AppContainer.live.get().markSleep("起床", source: "快捷指令")
        return .result()
    }
}
struct MorningIntent: AppIntent {
    static var title: LocalizedStringResource = "日臻 · 打开晨间规划"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        AppDelegate.queue(OpenEvent(target: "morning"))
        return .result()
    }
}
struct AreteShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: BedtimeIntent(), phrases: ["用\(.applicationName)记录准备睡觉"], shortTitle: "准备睡觉", systemImageName: "moon")
        AppShortcut(intent: WakeIntent(), phrases: ["用\(.applicationName)记录起床"], shortTitle: "记录起床", systemImageName: "sunrise")
        AppShortcut(intent: MorningIntent(), phrases: ["在\(.applicationName)安排今天"], shortTitle: "晨间规划", systemImageName: "calendar")
    }
}
