import SwiftUI

struct PreferencesFields: View {
    @Binding var p: Preferences
    var body: some View {
        Section("生活节律") {
            TextField("长期个人目标", text: $p.goal, axis: .vertical)
            MinutePicker(title: "晨间规划", minute: $p.morning)
            MinutePicker(title: "晚间复盘", minute: $p.evening)
            MinutePicker(title: "预期入睡", minute: $p.bedtime)
            Toggle("晨间规划提醒", isOn: Binding(get: { p.morningReminder ?? true }, set: { p.morningReminder = $0 }))
            Toggle("晚间复盘提醒", isOn: Binding(get: { p.reviewReminder ?? true }, set: { p.reviewReminder = $0 }))
            Toggle("睡前准备提醒", isOn: $p.bedtimeReminder)
            if p.bedtimeReminder {
                Stepper("提前 \(p.bedtimeLead ?? 30) 分钟", value: Binding(get: { p.bedtimeLead ?? 30 }, set: { p.bedtimeLead = $0 }), in: 0...120, step: 5)
            }
            Toggle("允许日臻发送通知", isOn: $p.reminders)
            Toggle("接收习惯提醒", isOn: $p.habitReminders)
        }
        Section("Ari 的陪伴方式") {
            Picker("偏好人格", selection: $p.persona) {
                ForEach(AreteCopy.personas, id: \.self) { Text($0) }
            }
            Picker("监督授权", selection: $p.level) {
                Text("仅读取本地记录 · L0").tag(0)
                Text("提供建议 · L1").tag(1)
                Text("轻量行动 · L2").tag(2)
                Text("确认后调整计划 · L3").tag(3)
            }
            Toggle("允许坚定提醒", isOn: $p.strictConsent)
            Toggle("接受娱乐冲动建议", isOn: $p.entertainmentHelp)
            Toggle("允许 Ari 在本机参考情绪、精力和历史反馈", isOn: Binding(get: { p.contextConsent == true }, set: { p.contextConsent = $0 }))
        }
    }
}
struct SettingsView: View {
    @Environment(AppContainer.self) var store
    @Environment(\.dismiss) var dismiss
    @State private var draft = Preferences()
    @State private var notificationStatus = ""
    @Environment(\.openURL) var openURL
    @Environment(\.scenePhase) var phase
    var body: some View {
        Form {
            Section { Label("Arete｜日臻", systemImage: "leaf")
                Text("以行动塑造自我。").foregroundStyle(.secondary)
            }
            PreferencesFields(p: $draft)
            Section("任务提醒") {
                LabeledContent("iPhone 通知权限", value: notificationStatus)
                Button("打开系统设置") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                Stepper("提前 \(draft.before) 分钟（0 关闭）", value: $draft.before, in: 0...60)
                Stepper("延迟操作推后 \(draft.snoozeMinutes ?? 10) 分钟", value: Binding(get: { draft.snoozeMinutes ?? 10 }, set: { draft.snoozeMinutes = $0 }), in: 1...60)
                Toggle("开始时提醒", isOn: $draft.startReminder)
                Stepper("未开始 \(draft.followUp) 分钟后询问（0 关闭）", value: $draft.followUp, in: 0...60)
            }
            Button("保存设置") {
                if store.attempt({ try store.commit { $0.preferences = draft } }) {
                    if draft.reminders { Task { await store.requestNotifications() } }
                    dismiss()
                }
            }
            Section("授权管理 · 立即生效") {
                Button(store.data.preferences.paused ? "恢复监督" : "一键暂停监督") {
                    _ = store.attempt { try store.commit { $0.preferences.paused.toggle() } }; draft = store.data.preferences
                }
                Button("撤销 Ari 授权") {
                    _ = store.attempt { try store.commit { $0.preferences.level = 0; $0.preferences.strictConsent = false; $0.preferences.paused = true } }; draft = store.data.preferences
                }
                Button("恢复默认偏好") {
                    _ = store.attempt { try store.commit { j in
                        let goal = j.preferences.goal
                        j.preferences = Preferences(); j.preferences.onboarded = true; j.preferences.goal = goal
                    } }; draft = store.data.preferences
                }
                NavigationLink("Ari 的记忆", value: Route.memories)
            }
        }.journalForm().navigationTitle("设置").onAppear { draft = store.data.preferences }
        .task(id: phase) { notificationStatus = await store.notifications.statusDescription() }
    }
}
