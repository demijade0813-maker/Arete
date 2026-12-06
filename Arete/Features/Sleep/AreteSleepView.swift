import SwiftUI

struct SleepView: View {
    @Environment(AppContainer.self) var store
    @State private var start = Date().addingTimeInterval(-8 * 3600)
    @State private var end = Date()
    @State private var editing: UUID?
    @State private var source = "手动"
    @State private var message = ""
    @State private var importing = false
    var body: some View {
        Form {
            Section("作息参考") {
                Button("准备睡觉") { mark("准备睡觉") }
                Button("确认入睡时间为现在") { mark("自报入睡"); start = store.clock.now }
                Button("记录起床时间为现在") { mark("起床"); end = store.clock.now }
                ForEach(store.data.signals.suffix(8).reversed()) { s in
                    Button("\(s.kind) · \(s.time.formatted()) · \(s.source)") {
                        if s.kind == "起床" { end = s.time } else { start = s.time }
                        source = s.source
                    }
                }
            }
            Section(editing == nil ? "确认或补录睡眠" : "编辑睡眠区间") {
                DatePicker("入睡", selection: $start)
                DatePicker("起床", selection: $end)
                Button("确认并保存睡眠") {
                    let e = SleepEntry(id: editing ?? UUID(), start: start, end: end, kind: "睡眠", source: source, confirmed: true)
                    if store.attempt({ try store.saveSleep(e) }) { editing = nil; source = "手动"; message = "已保存确认区间。" }
                }
            }
            Section("健康数据") {
                Button("读取近七天的睡眠") {
                    importing = true
                    Task {
                        defer { importing = false }
                        do {
                            let now = store.clock.now
                            let count = try await store.importSleep(provider: HealthKitSleepProvider(), window: DateInterval(start: store.calendar.date(byAdding: .day, value: -7, to: now)!, end: now))
                            message = count == 0 ? "没有可读取的睡眠样本，可继续手动记录。" : "读取到 \(count) 条样本，重复样本已合并。"
                        } catch { message = error.localizedDescription }
                    }
                }.disabled(importing)
                if !message.isEmpty { Text(message) }
            }
            Section("已记录区间") {
                if store.data.sleeps.isEmpty { Text("尚无睡眠记录") }
                ForEach(store.data.sleeps.sorted { $0.end > $1.end }) { e in
                    VStack(alignment: .leading) {
                        Text("\(e.start.formatted()) – \(e.end.formatted())")
                        Text("\(e.kind) · \(e.source) · \(e.confirmed ? "已确认" : "来源估计")").font(.caption)
                        if e.confirmed { Button("修改区间") { editing = e.id; start = e.start; end = e.end; source = e.source } }
                    }
                }
            }
        }.journalForm().navigationTitle("睡眠")
    }
    func mark(_ kind: String) { _ = store.attempt { try store.markSleep(kind, source: "手动") } }
}
