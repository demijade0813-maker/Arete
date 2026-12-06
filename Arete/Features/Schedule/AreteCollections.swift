import SwiftUI

struct PoolView: View {
    @Environment(AppContainer.self) var store
    @State private var name = ""
    var body: some View {
        Form {
            Section("以后想做") {
                TextField("任务名称", text: $name)
                Button("加入任务池") {
                    if store.attempt({ try store.commit { $0.pool.append(PoolItem(name: name)) } }) { name = "" }
                }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            Section("待安排") {
                if store.data.pool.isEmpty { Text("任务池为空") }
                ForEach(store.data.pool) { item in Text(item.name) }
            }
        }.journalForm().navigationTitle("任务池")
    }
}
struct FixedView: View {
    @Environment(AppContainer.self) var store
    @State private var name = ""
    @State private var minute = 540
    @State private var duration = 60
    @State private var weekday = 0
    @State private var editing: UUID?
    var body: some View {
        Form {
            Section("重复安排") {
                TextField("日程名称", text: $name)
                MinutePicker(title: "开始", minute: $minute)
                Stepper("持续 \(duration) 分钟", value: $duration, in: 5...720, step: 5)
                WeekPicker(weekday: $weekday)
                Button("保存固定日程") {
                    if store.attempt({ try store.commit { j in
                        guard minute + duration <= 1440 else { throw AreteError.invalid("请在当天结束前留足时间。") }
                        let p = Pattern(id: editing ?? UUID(), name: name, minute: minute, duration: duration, weekday: weekday)
                        j.patterns.removeAll { $0.id == editing }; j.patterns.append(p)
                    } }) { name = ""; editing = nil }
                }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            ForEach(store.data.patterns) { p in
                Button("\(p.name) · \(String(format: "%02d:%02d", p.minute / 60, p.minute % 60))") {
                    name = p.name; minute = p.minute; duration = p.duration; weekday = p.weekday; editing = p.id
                }.swipeActions {
                    Button("停止重复") { _ = store.attempt { try store.commit { $0.patterns.removeAll { $0.id == p.id } } } }
                }
            }
        }.journalForm().navigationTitle("固定日程")
    }
}
struct WeekPicker: View {
    @Binding var weekday: Int
    var body: some View {
        Picker("重复", selection: $weekday) {
            Text("每天").tag(0)
            ForEach(1...7, id: \.self) { n in Text(Calendar.current.weekdaySymbols[n - 1]).tag(n) }
        }
    }
}
