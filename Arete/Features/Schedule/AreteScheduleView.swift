import SwiftUI

struct ScheduleView: View {
    @State private var date = Date()
    var body: some View {
        List {
            DatePicker("查看日期", selection: $date, displayedComponents: .date)
            PlanRows(date: date)
            Section { NavigationLink("任务池", value: Route.pool); NavigationLink("固定日程", value: Route.fixed) }
        }.journalForm().navigationTitle("日程")
    }
}
struct PlanRows: View {
    @Environment(AppContainer.self) var store
    let date: Date
    @State private var templateName = ""
    var body: some View {
        let plan = store.plan(date)
        Section("时间轴") {
            if plan.blocks.isEmpty { Text("这一天还没有安排。").foregroundStyle(.secondary) }
            ForEach(plan.blocks) { b in
                NavigationLink(value: Route.edit(date, b.id)) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(b.start.formatted(date: .omitted, time: .shortened)) – \(b.end.formatted(date: .omitted, time: .shortened))").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        Label(b.title, systemImage: b.locked ? "lock" : "circle")
                        Text("\(b.category) · \(b.state.rawValue)").font(.caption)
                    }.padding(.vertical, 4)
                }.draggable(b.id.uuidString).dropDestination(for: String.self) { values, _ in
                    guard let source = plan.blocks.first(where: { $0.id.uuidString == values.first }) else { return false }
                    return store.attempt { try store.reorder(source, before: b, day: date) }
                }
            }
            NavigationLink("添加时间块", value: Route.edit(date, nil))
        }
        Section("规划工具") {
            Button("载入当天固定日程") { _ = store.attempt { try store.generateFixed(date) } }
            Button("复制昨日计划") {
                let yesterday = store.calendar.date(byAdding: .day, value: -1, to: date)!
                _ = store.attempt { try store.copyBlocks(store.plan(yesterday).blocks, to: date) }
            }
            ForEach(store.data.templates) { t in Button("使用模板 · \(t.name)") { _ = store.attempt { try store.copyBlocks(t.blocks, to: date) } } }
            TextField("新模板名称", text: $templateName)
            Button("存为模板") {
                if store.attempt({ try store.commit { $0.templates.append(PlanTemplate(name: templateName, blocks: plan.blocks)) } }) { templateName = "" }
            }.disabled(templateName.trimmingCharacters(in: .whitespaces).isEmpty || plan.blocks.isEmpty)
        }
    }
}
struct BlockEditor: View {
    @Environment(AppContainer.self) var store
    @Environment(\.dismiss) var dismiss
    let date: Date
    let id: UUID?
    @State private var draft = Block(title: "", start: Date(), end: Date())
    @State private var selected: UUID?
    @State private var confirmed = false
    var existing: Block? { store.plan(date).blocks.first { $0.id == id } }
    var body: some View {
        Form {
            if id == nil {
                Picker("从任务池选取", selection: $selected) {
                    Text("新任务").tag(UUID?.none)
                    ForEach(store.data.pool) { Text($0.name).tag(Optional($0.id)) }
                }.onChange(of: selected) { _, new in
                    if let item = store.data.pool.first(where: { $0.id == new }) { draft.title = item.name; draft.category = item.category }
                }
            }
            TextField("任务名称", text: $draft.title)
            DatePicker("开始时间", selection: $draft.start, displayedComponents: .hourAndMinute)
            DatePicker("结束时间", selection: $draft.end, displayedComponents: .hourAndMinute)
            Picker("分类", selection: $draft.category) {
                ForEach(Array(Set(AreteCopy.categories + [draft.category])).sorted(), id: \.self) { Text($0) }
            }
            TextField("自定义分类", text: $draft.category)
            Stepper("优先级 \(draft.priority)", value: $draft.priority, in: 1...3)
            TextField("预计成果", text: $draft.outcome, axis: .vertical)
            Toggle("锁定日程", isOn: $draft.locked)
            Toggle("任务提醒", isOn: $draft.reminder)
            if existing?.locked == true { Toggle("我确认本次更改锁定日程", isOn: $confirmed) }
            Button("保存时间块") {
                if store.attempt({ try store.saveBlock(draft, on: date, confirmed: confirmed, poolID: selected) }) { dismiss() }
            }.disabled(existing?.state.active == false)
            if let b = existing, b.state.active {
                Section("执行与调整") {
                    NavigationLink("进入专注", value: Route.focus(b.id))
                    ForEach([BlockState.running, .done, .partial, .cancelled, .pooled], id: \.rawValue) { state in
                        Button(state.rawValue) {
                            if store.attempt({ try store.changeState(b, date: date, state: state) }) { dismiss() }
                        }.disabled(b.locked && !confirmed)
                    }
                    Button("顺延到明天同一时间") {
                        if store.attempt({ try store.postpone(b, on: date, confirmed: confirmed) }) { dismiss() }
                    }.disabled(b.locked && !confirmed)
                }
            }
        }.journalForm().navigationTitle("时间块").onAppear {
            if let existing { draft = existing }
            else {
                let start = store.plan(date).blocks.last?.end ?? store.calendar.date(bySettingHour: 9, minute: 0, second: 0, of: date)!
                draft = Block(title: "", start: start, end: start.addingTimeInterval(1800))
            }
        }
    }
}
extension AppContainer {
    func postpone(_ block: Block, on date: Date, confirmed: Bool) throws {
        guard !block.locked || confirmed else { throw AreteError.invalid("请确认移动锁定日程。") }
        let next = calendar.date(byAdding: .day, value: 1, to: date)!
        var destination = plan(next)
        var copy = block
        copy.id = UUID(); copy.fixedID = nil; copy.state = .planned
        copy.start = calendar.date(byAdding: .day, value: 1, to: block.start)!
        copy.end = calendar.date(byAdding: .day, value: 1, to: block.end)!
        destination.blocks.append(copy); destination.blocks.sort { $0.start < $1.start }
        try Planner.validate(destination.blocks, day: next, calendar: calendar)
        destination.changes.append(Revision(time: clock.now, reason: "接收顺延任务", blocks: destination.blocks))
        try updatePlan(date, reason: "顺延至明日") { p, j in
            guard let i = p.blocks.firstIndex(where: { $0.id == block.id && $0.state.active }) else { throw AreteError.invalid("任务已变更。") }
            p.blocks[i].state = .cancelled
            j.plans.removeAll { calendar.isDate($0.day, inSameDayAs: next) }; j.plans.append(destination)
        }
    }
}
