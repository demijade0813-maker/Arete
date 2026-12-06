import Foundation

struct Preferences: Codable, Equatable {
    var onboarded = false
    var goal = ""
    var morning = 480
    var evening = 1260
    var bedtime = 1380
    var bedtimeReminder = false
    var bedtimeLead: Int?
    var snoozeMinutes: Int?
    var morningReminder: Bool?
    var reviewReminder: Bool?
    var reminders = false
    var before = 5
    var followUp = 10
    var startReminder = true
    var habitReminders = true
    var entertainmentHelp = true
    var level = 1
    var paused = false
    var contextConsent: Bool?
    var lastMorningPrompt: Date?
    var strictConsent = false
    var persona = "教练型"
}

enum BlockState: String, Codable, CaseIterable {
    case planned = "待开始", running = "执行中", done = "已完成", partial = "部分完成", cancelled = "已取消", pooled = "已回任务池"
    var active: Bool { self == .planned || self == .running }
}

struct Block: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var start: Date
    var end: Date
    var category = "学习"
    var priority = 2
    var outcome = ""
    var locked = false
    var reminder = true
    var state = BlockState.planned
    var fixedID: UUID?
}
struct Revision: Codable, Identifiable {
    var id = UUID()
    var time: Date
    var reason: String
    var blocks: [Block]
}
struct Plan: Codable, Identifiable {
    var id: Date { day }
    var day: Date
    var blocks: [Block] = []
    var original: [Block]?
    var changes: [Revision] = []
}
struct Pattern: Codable, Identifiable {
    var id = UUID()
    var name: String
    var minute: Int
    var duration: Int
    var weekday: Int // Calendar weekday; 0 = every day
}
struct PoolItem: Codable, Identifiable {
    var id = UUID()
    var name: String
    var category = "学习"
}
struct PlanTemplate: Codable, Identifiable {
    var id = UUID()
    var name: String
    var blocks: [Block]
}
struct PauseInterval: Codable {
    var start: Date
    var end: Date?
}
struct FocusSession: Codable, Identifiable {
    var id = UUID()
    var blockID: UUID?
    var start: Date
    var target: TimeInterval
    var end: Date?
    var accumulated: TimeInterval = 0
    var segmentStart: Date?
    var pauses: [PauseInterval] = []
    var result: String?
    var interruption = ""
    var purpose: String?
}
struct SleepEntry: Codable, Identifiable {
    var id = UUID()
    var start: Date
    var end: Date
    var kind: String
    var source: String
    var confirmed: Bool
}
struct SleepSignal: Codable, Identifiable {
    var id = UUID()
    var time: Date
    var kind: String
    var source: String
}
struct HabitVersion: Codable {
    var from: Date
    var name: String
    var trigger = ""
    var minimum = ""
    var weekday = 0
    var reminder: Int?
    var status = "启用"
}
struct Habit: Codable, Identifiable {
    var id = UUID()
    var versions: [HabitVersion]
    func version(at day: Date) -> HabitVersion? { versions.last { $0.from <= day } }
}
struct HabitLog: Codable, Identifiable {
    var id = UUID()
    var habit: UUID
    var day: Date
    var value: String
}
struct Review: Codable, Identifiable {
    var id: Date { day }
    var day: Date
    var mood: Int?
    var energy: Int?
    var entertainment: Int?
    var ratings: [String: Int] = [:]
    var notes: [String: String] = [:]
}
struct InterventionLog: Codable, Identifiable {
    var id = UUID()
    var time: Date
    var advice: Advice
    var actual = "仅查看"
    var feedback = ""
    var outcome = ""
}
struct Memory: Codable, Identifiable {
    var id = UUID()
    var text: String
    var evidence: String
    var updated: Date
    var confidence: Double
    var category = "个人目标"
}
struct Advice: Codable, Equatable {
    var trigger: String
    var observed_facts: [String]
    var possible_barrier: String
    var confidence: Double
    var persona: String
    var message: String
    var recommended_action: String
    var required_permission: Int
    var requires_confirmation: Bool
}
struct Journal: Codable {
    var version = 1
    var preferences = Preferences()
    var plans: [Plan] = []
    var patterns: [Pattern] = []
    var pool: [PoolItem] = []
    var templates: [PlanTemplate] = []
    var sessions: [FocusSession] = []
    var sleeps: [SleepEntry] = []
    var signals: [SleepSignal] = []
    var habits: [Habit] = []
    var habitLogs: [HabitLog] = []
    var reviews: [Review] = []
    var interventions: [InterventionLog] = []
    var memories: [Memory] = []
}
enum AreteError: LocalizedError {
    case invalid(String)
    var errorDescription: String? {
        switch self { case .invalid(let message): return message }
    }
}
