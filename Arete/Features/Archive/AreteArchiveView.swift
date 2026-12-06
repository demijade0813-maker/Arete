import SwiftUI
import Charts
import UniformTypeIdentifiers

struct ArchiveView: View {
    @Environment(AppContainer.self) var store
    @State private var date = Date()
    @State private var period = Period.day
    @State private var metric = "专注分钟"
    @State private var file = AreteFile()
    @State private var type = UTType.json
    @State private var name = "Arete"
    @State private var exporting = false
    @State private var importing = false
    @State private var pending: Journal?
    @State private var confirm = false
    private var days: [DaySummary] {
        period.days(around: date, calendar: store.calendar).map { DaySummary(store.data, date: $0, calendar: store.calendar) }
    }
    private func value(_ s: DaySummary) -> Double? {
        switch metric {
        case "情绪": s.review.mood.map(Double.init)
        case "精力": s.review.energy.map(Double.init)
        case "睡眠小时": s.sleep.map { $0 / 3600 }
        default: s.focus.map { $0 / 60 }
        }
    }
    var body: some View {
        List {
            Picker("范围", selection: $period) { ForEach(Period.allCases, id: \.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
            DatePicker("日期", selection: $date, displayedComponents: .date)
            if period == .day { DayHistory(date: date) }
            else {
                Section("本期趋势") {
                    Picker("指标", selection: $metric) { ForEach(["专注分钟","睡眠小时","情绪","精力"], id: \.self) { Text($0) } }
                    if days.contains(where: { value($0) != nil }) {
                        Chart(days) { s in
                            if let n = value(s) { BarMark(x: .value("日期", s.day, unit: .day), y: .value(metric, n)).foregroundStyle(AreteTheme.sage) }
                        }.frame(height: 180)
                    } else { Text("本期还没有这项记录。") }
                }
                ForEach(days) { s in
                    Button { date = s.day; period = .day } label: {
                        LabeledContent(s.day.formatted(.dateTime.month().day()), value: value(s).map { String(format: "%.1f", $0) } ?? "未记录")
                    }
                }
            }
            Section("导出与恢复") {
                Button("导出完整档案 · JSON") { _ = store.attempt { try prepare(AreteBackup.encoder().encode(store.data), .json, "Arete-档案.json") } }
                Button("导出所选时段 · CSV") { prepare(AreteExport.csv(days), .commaSeparatedText, "Arete-统计.csv") }
                Button("导出所选时段 · Markdown") { prepare(AreteExport.markdown(days), .plainText, "Arete-回顾.md") }
                Button("备份所有数据") { _ = store.attempt { try prepare(AreteBackup.encode(store.data), .json, "Arete-备份.json") } }
                Button("从日臻备份恢复") { importing = true }
            }
        }.journalForm().navigationTitle("生活档案")
        .fileExporter(isPresented: $exporting, document: file, contentType: type, defaultFilename: name) { result in
            if case .failure(let e) = result { store.problem = e.localizedDescription }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            _ = store.attempt {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= 64 * 1024 * 1024 else { throw AreteError.invalid("备份超过 64 MB。") }
                pending = try AreteBackup.decode(Data(contentsOf: url)); confirm = true
            }
        }
        .confirmationDialog("恢复这份备份？", isPresented: $confirm, titleVisibility: .visible) {
            Button("确认恢复") {
                if let pending { _ = store.attempt { try store.commit { j in j = try AreteBackup.merge(j, imported: pending) } } }
                pending = nil
            }
            Button("取消", role: .cancel) { pending = nil }
        } message: {
            if let j = pending {
                Text("将合并 \(j.plans.count) 天计划、\(j.sessions.count) 次计时及其他记录，遇到冲突会停止。恢复目标与设置，包括监督 L\(j.preferences.level)、\(j.preferences.paused ? "已暂停" : "未暂停")、坚定提醒\(j.preferences.strictConsent ? "开启" : "关闭")、本机情绪上下文\(j.preferences.contextConsent == true ? "开启" : "关闭")、通知\(j.preferences.reminders ? "开启" : "关闭")。")
            }
        }
    }
    private func prepare(_ data: Data, _ type: UTType, _ name: String) {
        file = AreteFile(data); self.type = type; self.name = name; exporting = true
    }
}
struct DayHistory: View {
    @Environment(AppContainer.self) var store
    let date: Date
    var body: some View {
        let s = DaySummary(store.data, date: date, calendar: store.calendar)
        let plan = store.plan(date)
        Section("当天概览") {
            SummaryRows(s: s)
            LabeledContent("情绪 / 精力", value: "\(s.review.mood.map(String.init) ?? "未记录") / \(s.review.energy.map(String.init) ?? "未记录")")
        }
        Section("计划与执行") {
            if let original = plan.original {
                DisclosureGroup("原始计划 · \(original.count) 项") { blockList(original) }
            }
            blockList(plan.blocks)
            ForEach(plan.changes) { r in
                DisclosureGroup("\(r.time.formatted(date: .omitted, time: .standard)) · \(r.reason)") { blockList(r.blocks) }
            }
        }
        Section("习惯与专注") {
            ForEach(store.data.habitLogs.filter { store.calendar.isDate($0.day, inSameDayAs: date) }) { log in
                let h = store.data.habits.first { $0.id == log.habit }
                LabeledContent(h?.version(at: s.day)?.name ?? "习惯", value: log.value)
            }
            ForEach(store.data.sessions.filter { store.calendar.isDate($0.start, inSameDayAs: date) }) { session in
                DisclosureGroup(session.result ?? "等待结束确认") {
                    Text("开始 \(session.start.formatted())")
                    if let end = session.end { Text("结束 \(end.formatted())") }
                    Text("累计计时 \(DaySummary.duration(session.accumulated))")
                    if !session.interruption.isEmpty { Text(session.interruption) }
                    ForEach(Array(session.pauses.enumerated()), id: \.offset) { pair in
                        Text("\(pair.element.start.formatted()) – \(pair.element.end?.formatted() ?? "暂停中")")
                    }
                }
            }
        }
        Section("Ari 的记录") {
            let logs = store.data.interventions.filter { store.calendar.isDate($0.time, inSameDayAs: date) }
            if logs.isEmpty { Text("未记录") }
            ForEach(logs) { log in DisclosureGroup(log.advice.trigger) { AdviceDetail(id: log.id) } }
        }
        Section("当天复盘") {
            if s.review.notes.isEmpty && s.review.ratings.isEmpty { Text("未填写主观复盘") }
            ForEach(AreteCopy.dimensions, id: \.self) { k in if let v = s.review.ratings[k] { LabeledContent(k, value: "\(v)/5") } }
            ForEach(AreteCopy.prompts, id: \.self) { k in if let v = s.review.notes[k], !v.isEmpty { Text(k).font(.headline); Text(v) } }
        }
    }
    @ViewBuilder private func blockList(_ blocks: [Block]) -> some View {
        if blocks.isEmpty { Text("暂无时间块").foregroundStyle(.secondary) }
        ForEach(blocks) { b in
            VStack(alignment: .leading) { Text(b.title); Text("\(b.start.formatted(date: .omitted, time: .shortened)) – \(b.end.formatted(date: .omitted, time: .shortened)) · \(b.state.rawValue)").font(.caption) }
        }
    }
}
