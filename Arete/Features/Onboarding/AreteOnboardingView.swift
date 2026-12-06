import SwiftUI

struct OnboardingView: View {
    @Environment(AppContainer.self) var store
    @State private var draft = Preferences()
    @State private var fixedName = ""
    @State private var minute = 540
    @State private var duration = 60
    var body: some View {
        NavigationStack {
            Form {
                Section { Text("以行动塑造自我。").font(AreteType.heading)
                    Text("从你想留给自己的时间开始。这里的选择，以后都可以修改。").foregroundStyle(.secondary)
                }
                PreferencesFields(p: $draft)
                Section("每天的固定日程（可选）") {
                    TextField("例如：晨间散步", text: $fixedName)
                    MinutePicker(title: "开始", minute: $minute)
                    Stepper("时长 \(duration) 分钟", value: $duration, in: 5...240, step: 5)
                }
                Button("保存并开始") { finish(skip: false) }.accessibilityIdentifier("onboard.save")
            }.journalForm().navigationTitle("Arete · 日臻")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("跳过") { finish(skip: true) }.accessibilityIdentifier("onboard.skip")
                }
            }
        }
    }
    private func finish(skip: Bool) {
        var prefs = skip ? Preferences() : draft
        prefs.onboarded = true
        let ok = store.attempt { try store.commit { j in
            j.preferences = prefs
            if !skip && !fixedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                guard minute + duration <= 1440 else { throw AreteError.invalid("固定日程超出了当天。") }
                j.patterns.append(Pattern(name: fixedName, minute: minute, duration: duration, weekday: 0))
            }
        } }
        if ok && prefs.reminders { Task { await store.requestNotifications() } }
    }
}
