import SwiftUI

struct SummaryRows: View {
    let s: DaySummary
    var body: some View {
        LabeledContent("原始计划", value: DaySummary.rate(s.originalDone, s.originalTotal))
        LabeledContent("调整后计划", value: DaySummary.rate(s.currentDone, s.currentTotal))
        LabeledContent("完成 / 部分完成", value: s.currentTotal == nil ? "未记录" : "\(s.currentDone) / \(s.partial)")
        LabeledContent("实际专注", value: DaySummary.duration(s.focus))
        LabeledContent("习惯完成", value: s.habits.total == 0 ? "暂无适用习惯" : DaySummary.rate(s.habits.done, s.habits.total))
        LabeledContent("专注中断", value: s.interruptions.map(String.init) ?? "未记录")
        LabeledContent("手动记录娱乐", value: s.review.entertainment.map { "\($0) 分钟" } ?? "未记录")
        LabeledContent("昨晚睡眠", value: DaySummary.duration(s.sleep))
    }
}
struct DailyReviewView: View {
    @Environment(AppContainer.self) var store
    @Environment(\.dismiss) var dismiss
    @State private var review = Review(day: Date())
    @State private var entertainment = ""
    var body: some View {
        Form {
            Section("今天的记录") { SummaryRows(s: DaySummary(store.data, date: review.day, calendar: store.calendar)) }
            Section("我的感受 · 可跳过") {
                ForEach(AreteCopy.dimensions, id: \.self) { key in
                    ScorePicker(title: key, value: Binding(get: { review.ratings[key] }, set: { review.ratings[key] = $0 }))
                }
                TextField("娱乐分钟数（手动，可留空）", text: $entertainment).keyboardType(.numberPad)
            }
            Section("给自己留几句话") {
                ForEach(AreteCopy.prompts, id: \.self) { key in
                    TextField(key, text: Binding(get: { review.notes[key] ?? "" }, set: { review.notes[key] = $0 }), axis: .vertical)
                }
            }
            Button("保存复盘") {
                if store.attempt({
                    let value = Int(entertainment)
                    guard entertainment.isEmpty || (value.map { (0...1440).contains($0) } ?? false) else { throw AreteError.invalid("娱乐时间可以留空，也可以填写 0 至 1440 的整数。") }
                    review.entertainment = value
                    try store.saveReview(review)
                }) { dismiss() }
            }
        }.journalForm().navigationTitle("晚间复盘").onAppear {
            review = store.review(store.today); entertainment = review.entertainment.map(String.init) ?? ""
        }
    }
}
