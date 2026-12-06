import SwiftUI

struct MorningPlanningView: View {
    @Environment(AppContainer.self) var store
    @Environment(\.dismiss) var dismiss
    var body: some View {
        List {
            Text("今天，想把时间留给什么？").font(AreteType.heading)
            PlanRows(date: store.today)
            Section {
                NavigationLink("打开任务池", value: Route.pool)
                NavigationLink("管理固定日程", value: Route.fixed)
                Button("确认今天的安排") { if store.attempt({ try store.confirmPlan(store.today) }) { dismiss() } }
                    .accessibilityIdentifier("plan.confirm")
                Button("稍后再规划") { dismiss() }.accessibilityIdentifier("plan.later")
            }
        }.journalForm().navigationTitle("晨间规划").onAppear { _ = store.attempt { try store.generateFixed(store.today) } }
    }
}
