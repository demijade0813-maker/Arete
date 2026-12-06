import SwiftUI

struct TodayView: View {
    @Environment(AppContainer.self) var store
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { tick in
            let now = tick.date
            let p = store.plan(now)
            let current = p.blocks.first { $0.state.active && $0.start <= now && now < $0.end }
            let next = p.blocks.first { $0.state.active && $0.start > now }
            let s = DaySummary(store.data, date: now, calendar: store.calendar)
            ScrollView {
                VStack(alignment: .leading, spacing: AreteSpace.gap) {
                    Text(now.formatted(.dateTime.month().day().weekday(.wide))).font(.subheadline).foregroundStyle(.secondary)
                    Text(greeting(now)).font(AreteType.title).accessibilityAddTraits(.isHeader)
                    PaperCard(title: "此刻") {
                        Text(current?.title ?? "现在有一段留白").font(AreteType.heading)
                        if let current { Text(current.outcome.isEmpty ? current.category : current.outcome).foregroundStyle(.secondary) }
                        NavigationLink(store.currentFocus == nil ? "开始专注" : "回到专注", value: Route.focus(current?.id))
                            .buttonStyle(.borderedProminent).controlSize(.large)
                        Divider()
                        Text(next.map { "接下来 · \($0.start.formatted(date: .omitted, time: .shortened))  \($0.title)" } ?? "接下来没有已安排的任务")
                    }
                    PaperCard(title: "今天的安排") {
                        LabeledContent("计划进度", value: DaySummary.rate(s.currentDone, s.currentTotal))
                        NavigationLink("晨间规划", value: Route.morning).frame(minHeight: 44)
                        NavigationLink("晚间复盘", value: Route.review).frame(minHeight: 44)
                    }
                    PaperCard(title: "我的状态") {
                        NavigationLink(value: Route.sleep) { LabeledContent("昨晚睡眠", value: DaySummary.duration(s.sleep)) }
                        RatingRow(title: "情绪", date: now, energy: false)
                        RatingRow(title: "精力", date: now, energy: true)
                        LabeledContent("今日习惯", value: s.habits.total == 0 ? "暂无适用习惯" : DaySummary.rate(s.habits.done, s.habits.total))
                        LabeledContent("已确认专注", value: DaySummary.duration(s.focus))
                    }
                    PaperCard(title: "需要一点支持") {
                        ForEach(AreteCopy.triggers, id: \.self) { trigger in
                            NavigationLink(value: Route.intervention(trigger)) {
                                HStack { Text(trigger); Spacer(); Image(systemName: "chevron.right").font(.caption) }.frame(minHeight: 44)
                            }
                        }
                    }
                }.padding(AreteSpace.page)
            }.background(AreteTheme.paper)
        }.navigationTitle("Arete｜日臻").navigationBarTitleDisplayMode(.inline)
        .toolbar { NavigationLink(value: Route.settings) { Image(systemName: "slider.horizontal.3").accessibilityLabel("设置") } }
    }
    private func greeting(_ date: Date) -> String {
        switch store.calendar.component(.hour, from: date) { case 5..<11: "早上好"; case 11..<18: "下午好"; default: "晚上好" }
    }
}
struct RatingRow: View {
    @Environment(AppContainer.self) var store
    let title: String
    let date: Date
    let energy: Bool
    var body: some View {
        ScorePicker(title: title, value: Binding(get: {
            let r = store.review(date); return energy ? r.energy : r.mood
        }, set: { new in
            var r = store.review(date)
            if energy { r.energy = new } else { r.mood = new }
            _ = store.attempt { try store.saveReview(r) }
        }))
    }
}
