import SwiftUI

struct CompanionView: View {
    @Environment(AppContainer.self) var store
    @Environment(AppRouter.self) var router
    @State private var prompt = ""
    var body: some View {
        List {
            Section("Ari · 本地规则伙伴") {
                TextField("现在有什么想说的？", text: $prompt, axis: .vertical)
                Button("和 Ari 商量") { router.open(.intervention(prompt)); prompt = "" }
                    .disabled(prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.data.preferences.paused)
                NavigationLink("陪伴与授权设置", value: Route.settings)
                NavigationLink("管理记忆", value: Route.memories)
            }
            Section("对话与反馈") {
                if store.data.interventions.isEmpty { Text("还没有对话记录。") }
                ForEach(store.data.interventions.reversed()) { log in
                    DisclosureGroup(log.advice.trigger) { AdviceDetail(id: log.id) }
                }
            }
        }.journalForm().navigationTitle("Ari")
    }
}
struct InterventionView: View {
    @Environment(AppContainer.self) var store
    let trigger: String
    @State private var entry: UUID?
    var body: some View {
        Form {
            Section("你说") { Text(trigger).font(AreteType.heading) }
            if let entry { AdviceDetail(id: entry) }
            else if store.data.preferences.paused || store.data.preferences.level == 0 {
                Text("Ari 的建议已暂停。你仍然可以自己调整日程或休息。")
                NavigationLink("查看授权", value: Route.settings)
            }
        }.journalForm().navigationTitle("Ari").task(id: trigger) {
            guard entry == nil, !store.data.preferences.paused, store.data.preferences.level >= 1 else { return }
            do { entry = try await store.respond(to: trigger) }
            catch is CancellationError { return }
            catch { store.problem = error.localizedDescription }
        }
    }
}
struct AdviceDetail: View {
    @Environment(AppContainer.self) var store
    @Environment(AppRouter.self) var router
    let id: UUID
    @State private var outcome = ""
    var body: some View {
        if let log = store.data.interventions.first(where: { $0.id == id }) {
            let a = log.advice
            Section(a.persona) { Text(a.message); Text(a.observed_facts.joined(separator: " · ")).font(.footnote)
                Text("可能情况：\(a.possible_barrier) · 规则置信度 \(Int(a.confidence * 100))%").font(.footnote).foregroundStyle(.secondary)
                Text("建议：\(a.recommended_action) · L\(a.required_permission)")
                if log.actual == "仅查看" {
                    Button("我选择「\(a.recommended_action)」") { _ = store.attempt { try ActionExecutor.execute(log, store: store, router: router) } }
                } else { Text(log.actual) }
            }
            Section("后来怎样了") {
                Picker("反馈", selection: Binding(get: { log.feedback }, set: { value in
                    _ = store.attempt { try FeedbackCollector.update(id, store: store) { $0.feedback = value } }
                })) {
                    ForEach(["", "有帮助", "不适合", "尚不确定"], id: \.self) { Text($0.isEmpty ? "未反馈" : $0).tag($0) }
                }
                TextField("后续结果", text: $outcome)
                Button("保存结果") { _ = store.attempt { try FeedbackCollector.update(id, store: store) { $0.outcome = outcome } } }
            }.onAppear { outcome = log.outcome }
        }
    }
}
struct MemoriesView: View {
    @Environment(AppContainer.self) var store
    @State private var draft = Memory(text: "", evidence: "", updated: Date(), confidence: 1)
    var body: some View {
        Form {
            Section("用户管理的记忆") {
                TextField("记忆内容", text: $draft.text, axis: .vertical)
                TextField("依据或来源", text: $draft.evidence)
                Picker("类型", selection: $draft.category) {
                    ForEach(["个人目标","固定生活规律","历史行为","情绪与精力","策略效果"], id: \.self) { Text($0) }
                }
                Slider(value: $draft.confidence, in: 0...1, step: 0.1) { Text("可信度") }
                Text("可信度 \(Int(draft.confidence * 100))%")
                Button("保存记忆") {
                    draft.updated = store.clock.now
                    if store.attempt({ try MemoryManager.save(draft, to: store) }) { draft = Memory(text: "", evidence: "", updated: Date(), confidence: 1) }
                }
            }
            ForEach(store.data.memories) { m in
                Button { draft = m } label: {
                    VStack(alignment: .leading) { Text(m.text); Text("\(m.evidence) · \(m.updated.formatted())").font(.caption) }
                }.swipeActions {
                    Button("删除记忆", role: .destructive) { _ = store.attempt { try store.commit { $0.memories.removeAll { $0.id == m.id } } } }
                }
            }
        }.journalForm().navigationTitle("Ari 的记忆")
    }
}
