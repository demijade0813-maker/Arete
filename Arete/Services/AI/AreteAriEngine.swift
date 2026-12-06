import Foundation

enum AriAction: String, Codable, CaseIterable {
    case ask = "澄清情况", start = "五分钟启动", tiny = "最小行动拆解", delay = "冲动延迟", analyze = "困难分析", shrink = "任务缩减", schedule = "日程重排", rest = "休息恢复", restart = "自主重新开始"
    var level: Int {
        switch self { case .start, .delay: 2; case .shrink, .schedule: 3; default: 1 }
    }
}
enum PermissionGuard {
    static func check(_ action: AriAction, prefs: Preferences, confirmed: Bool, executing: Bool) throws {
        guard !prefs.paused, prefs.level >= (executing ? action.level : 1) else { throw AreteError.invalid("当前监督授权不足或已经暂停。你可以自在地安排下一步。") }
        if executing && action.level >= 2 && !confirmed { throw AreteError.invalid("这一步需要你确认。") }
    }
}
struct AriContext {
    var prompt: String
    var mood: Int?
    var energy: Int?
    var previousHelpful: String?
}
enum ContextCollector {
    static func collect(_ prompt: String, journal: Journal, date: Date, calendar: Calendar) -> AriContext {
        let record = journal.preferences.contextConsent == true ? journal.reviews.first { calendar.isDate($0.day, inSameDayAs: date) } : nil
        let previous = journal.preferences.contextConsent == true ? journal.interventions.last { $0.advice.trigger == prompt && $0.feedback == "有帮助" } : nil
        return AriContext(prompt: prompt, mood: record?.mood, energy: record?.energy, previousHelpful: previous?.advice.recommended_action)
    }
}
enum Barrier: String { case fatigue = "疲惫", mood = "情绪困扰", impulse = "娱乐冲动", start = "启动困难", frustration = "任务挫败", ordinary = "正常执行", unknown = "未知状态" }
enum StateRecognizer {
    static func recognize(_ c: AriContext) -> Barrier {
        if (c.energy ?? 5) <= 2 || ["累","疲惫","困了"].contains(where: c.prompt.contains) { return .fatigue }
        if (c.mood ?? 5) <= 2 || ["心情不好","难过","低落"].contains(where: c.prompt.contains) { return .mood }
        if ["玩手机","刷手机","娱乐"].contains(where: c.prompt.contains) { return .impulse }
        if ["不想开始","拖延","无法专注"].contains(where: c.prompt.contains) { return .start }
        if ["放弃","太难","挫败"].contains(where: c.prompt.contains) { return .frustration }
        if ["重新开始","正在做","进展顺利"].contains(where: c.prompt.contains) { return .ordinary }
        return .unknown
    }
}
protocol AIProvider { func advice(context: AriContext, preferences: Preferences) async throws -> Advice }
extension AppContainer {
    func respond(to trigger: String) async throws -> UUID {
        let prefs = data.preferences
        try PermissionGuard.check(.ask, prefs: prefs, confirmed: false, executing: false)
        let context = ContextCollector.collect(trigger, journal: data, date: today, calendar: calendar)
        let advice: Advice
        do {
            let result = try await ai.advice(context: context, preferences: prefs)
            advice = try AdviceSchema.validate(result, prefs: prefs)
        } catch {
            try Task.checkCancellation()
            advice = try StrategyEngine().advice(context: context, preferences: prefs)
        }
        try Task.checkCancellation()
        guard prefs == data.preferences else { throw AreteError.invalid("授权或偏好已经改变，请按当前设置重新提问。") }
        let log = InterventionLog(time: clock.now, advice: advice)
        try commit { $0.interventions.append(log) }
        return log.id
    }
}
struct StrategyEngine: AIProvider {
    func advice(context c: AriContext, preferences p: Preferences) throws -> Advice {
        try PermissionGuard.check(.ask, prefs: p, confirmed: false, executing: false)
        let barrier = StateRecognizer.recognize(c)
        var persona = p.persona
        if persona == "严格型" && !p.strictConsent { persona = "教练型" }
        var action: AriAction
        var message: String
        switch barrier {
        case .fatigue, .mood:
            persona = "温柔型"; action = .rest; message = "先腾出一点恢复的空间。放下手头的事，喝口水，等你准备好再决定。"
        case .impulse:
            action = p.entertainmentHelp ? .delay : .ask
            message = p.entertainmentHelp ? "可以先给自己五分钟，再决定要不要玩。你也可以选择一段有边界的娱乐时间。" : "你希望保留一段娱乐时间，还是稍后再决定？"
        case .start: action = .start; message = "只试五分钟。先打开材料，写下你能做的第一步。"
        case .frustration: action = .shrink; message = "哪一部分卡住了？可以缩短这次安排，只留下一个能看见的成果。"
        case .ordinary: action = .restart; message = "为接下来的一小步留出空间。你想从哪件事重新开始？"
        case .unknown: action = .ask; message = "你现在更像是累了、遇到具体困难，还是还没找到开始的方法？"
        }
        if barrier != .fatigue && barrier != .mood && ["调整日程", "计划太满", "时间冲突"].contains(where: c.prompt.contains) {
            action = .schedule
            message = "可以先保留固定安排，再为最重要的一件事留出时间。你可以打开日程，决定要调整哪一项。"
        }
        if action.level > p.level {
            action = barrier == .frustration ? .analyze : .tiny
            message = barrier == .frustration ? "先说说最困难的一处，你希望得到什么帮助？" : "挑一个只需要一小步的动作。你想自己试试哪一步？"
        }
        if c.previousHelpful == action.rawValue { message += " 上次你把这个办法标记为有帮助。" }
        if persona == "严格型" && barrier != .unknown { message = "按你选定的节奏，现在选一个具体动作。" + message }
        if persona == "观察型" && barrier != .unknown { message = "我记下了你的想法。需要时可以选择「\(action.rawValue)」。" }
        if persona == "理性型" && barrier != .unknown { message += " 可以在行动后比较实际用时与原计划。" }
        var facts = ["你输入了「\(c.prompt)」"]
        if let energy = c.energy { facts.append("当天自评精力 \(energy)/5") }
        if let mood = c.mood { facts.append("当天自评情绪 \(mood)/5") }
        let advice = Advice(trigger: c.prompt, observed_facts: facts, possible_barrier: barrier.rawValue, confidence: barrier == .unknown ? 0.2 : 0.65, persona: persona, message: message, recommended_action: action.rawValue, required_permission: action.level, requires_confirmation: action.level >= 2)
        return try AdviceSchema.validate(advice, prefs: p)
    }
}
enum AdviceSchema {
    static func decode(_ json: Data, prefs: Preferences) throws -> Advice {
        try validate(JSONDecoder().decode(Advice.self, from: json), prefs: prefs)
    }
    static func validate(_ a: Advice, prefs: Preferences) throws -> Advice {
        guard let action = AriAction(rawValue: a.recommended_action), (0...1).contains(a.confidence), !a.trigger.isEmpty,
              !a.observed_facts.isEmpty, !a.message.isEmpty, AreteCopy.personas.contains(a.persona),
              a.persona != "严格型" || prefs.strictConsent, a.required_permission == action.level,
              a.requires_confirmation == (action.level >= 2) else { throw AreteError.invalid("Ari 的建议格式无效。") }
        try PermissionGuard.check(action, prefs: prefs, confirmed: false, executing: false)
        return a
    }
}
@MainActor enum ActionExecutor {
    static func execute(_ log: InterventionLog, store: AppContainer, router: AppRouter) throws {
        let a = try AdviceSchema.validate(log.advice, prefs: store.data.preferences)
        guard let action = AriAction(rawValue: a.recommended_action) else { throw AreteError.invalid("未知操作。") }
        try PermissionGuard.check(action, prefs: store.data.preferences, confirmed: true, executing: true)
        switch action {
        case .start, .delay:
            try store.startFocus(minutes: 5, block: nil, purpose: action.rawValue, interventionID: log.id)
            router.open(.focus(nil))
            return
        case .schedule, .shrink: router.tab = .schedule
        default: break
        }
        try FeedbackCollector.update(log.id, store: store) { $0.actual = action.level == 3 ? "用户打开日程，自行决定修改" : "用户选择：" + action.rawValue }
    }
}
@MainActor enum FeedbackCollector {
    static func update(_ id: UUID, store: AppContainer, change: (inout InterventionLog) -> Void) throws {
        try store.commit { j in
            guard let i = j.interventions.firstIndex(where: { $0.id == id }) else { throw AreteError.invalid("找不到本条记录。") }
            change(&j.interventions[i])
        }
    }
}
@MainActor enum MemoryManager {
    static func save(_ memory: Memory, to store: AppContainer) throws {
        guard !memory.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !memory.evidence.isEmpty else { throw AreteError.invalid("请填写记忆及其依据。") }
        try store.commit { j in j.memories.removeAll { $0.id == memory.id }; j.memories.append(memory) }
    }
}
