import SwiftUI

enum HabitEngine {
    static let states = ["未记录","已完成","部分完成","已跳过","不适用"]
    static func due(_ j: Journal, day: Date, calendar: Calendar) -> [Habit] {
        j.habits.filter { h in
            guard let v = h.version(at: day), v.status == "启用" else { return false }
            return v.weekday == 0 || v.weekday == calendar.component(.weekday, from: day)
        }
    }
    static func value(_ j: Journal, habit: UUID, day: Date, calendar: Calendar) -> String {
        j.habitLogs.first { $0.habit == habit && calendar.isDate($0.day, inSameDayAs: day) }?.value ?? "未记录"
    }
    static func counts(_ j: Journal, day: Date, calendar: Calendar) -> (done: Int, total: Int) {
        let values = due(j, day: day, calendar: calendar).map { value(j, habit: $0.id, day: day, calendar: calendar) }.filter { $0 != "不适用" }
        return (values.filter { $0 == "已完成" }.count, values.count)
    }
}
extension AppContainer {
    func saveHabit(id: UUID?, version: HabitVersion) throws {
        guard !version.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw AreteError.invalid("请填写习惯名称。") }
        try commit { j in
            if let id, let i = j.habits.firstIndex(where: { $0.id == id }) {
                j.habits[i].versions.removeAll { $0.from == version.from }
                j.habits[i].versions.append(version)
                j.habits[i].versions.sort { $0.from < $1.from }
            } else { j.habits.append(Habit(versions: [version])) }
        }
    }
    func recordHabit(_ id: UUID, value: String) throws {
        guard HabitEngine.states.contains(value), HabitEngine.due(data, day: today, calendar: calendar).contains(where: { $0.id == id }) else { throw AreteError.invalid("这项习惯今天不适用。") }
        try commit { j in
            j.habitLogs.removeAll { $0.habit == id && calendar.isDate($0.day, inSameDayAs: today) }
            j.habitLogs.append(HabitLog(habit: id, day: today, value: value))
        }
    }
}
struct HabitsView: View {
    @Environment(AppContainer.self) var store
    var body: some View {
        List {
            Section("今日习惯") {
                let due = HabitEngine.due(store.data, day: store.today, calendar: store.calendar)
                if due.isEmpty { Text("暂无适用习惯") }
                ForEach(due) { habit in
                    if let v = habit.version(at: store.today) {
                        VStack(alignment: .leading) {
                            Text(v.name).font(.headline)
                            if !v.minimum.isEmpty { Text("最低标准 · \(v.minimum)") }
                            Picker("今日记录", selection: Binding(get: {
                                HabitEngine.value(store.data, habit: habit.id, day: store.today, calendar: store.calendar)
                            }, set: { value in _ = store.attempt { try store.recordHabit(habit.id, value: value) } })) {
                                ForEach(HabitEngine.states, id: \.self) { Text($0) }
                            }
                        }
                    }
                }
            }
            Section("管理与历史") {
                NavigationLink("新建习惯", value: Route.habit(nil))
                ForEach(store.data.habits) { h in
                    if let v = h.versions.last { NavigationLink("\(v.name) · \(v.status)", value: Route.habit(h.id)) }
                }
            }
        }.journalForm().navigationTitle("习惯")
    }
}
struct HabitEditor: View {
    @Environment(AppContainer.self) var store
    @Environment(\.dismiss) var dismiss
    let id: UUID?
    @State private var v = HabitVersion(from: Date(), name: "")
    @State private var notify = false
    @State private var minute = 1080
    var body: some View {
        Form {
            TextField("习惯名称", text: $v.name)
            TextField("触发条件", text: $v.trigger)
            TextField("最低执行标准", text: $v.minimum)
            WeekPicker(weekday: $v.weekday)
            Toggle("定时提醒", isOn: $notify)
            if notify { MinutePicker(title: "提醒时间", minute: $minute) }
            Picker("状态", selection: $v.status) { ForEach(["启用","暂停","归档"], id: \.self) { Text($0) } }
            Button("保存习惯") {
                v.from = store.today; v.reminder = notify ? minute : nil
                if store.attempt({ try store.saveHabit(id: id, version: v) }) { dismiss() }
            }
            Section("执行历史") {
                let logs = store.data.habitLogs.filter { $0.habit == id }.sorted { $0.day > $1.day }
                if logs.isEmpty { Text("尚无执行记录") }
                ForEach(logs) { log in Text("\(log.day.formatted(date: .abbreviated, time: .omitted)) · \(log.value)") }
            }
        }.journalForm().navigationTitle("习惯设置").onAppear {
            if let version = store.data.habits.first(where: { $0.id == id })?.versions.last {
                v = version; notify = v.reminder != nil; minute = v.reminder ?? minute
            }
        }
    }
}
