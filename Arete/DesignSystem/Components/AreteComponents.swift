import SwiftUI

struct PaperCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline).foregroundStyle(AreteTheme.accent)
            content
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(AreteTheme.card, in: RoundedRectangle(cornerRadius: 18))
    }
}
extension View {
    func journalForm() -> some View { scrollContentBackground(.hidden).background(AreteTheme.paper) }
}
struct MinutePicker: View {
    let title: String
    @Binding var minute: Int
    var body: some View {
        DatePicker(title, selection: Binding(get: {
            Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date()
        }, set: {
            minute = Calendar.current.component(.hour, from: $0) * 60 + Calendar.current.component(.minute, from: $0)
        }), displayedComponents: .hourAndMinute)
    }
}
struct ScorePicker: View {
    let title: String
    @Binding var value: Int?
    var body: some View {
        Picker(title, selection: $value) {
            Text("未记录").tag(Int?.none)
            ForEach(1...5, id: \.self) { n in Text("\(n)").tag(Optional(n)) }
        }
    }
}
enum AreteCopy {
    static let triggers = ["我想玩手机", "我不想开始", "我想放弃", "我无法专注", "我心情不好", "我真的很累", "我想重新开始"]
    static let personas = ["理性型", "严格型", "教练型", "温柔型", "观察型"]
    static let categories = ["学习", "工作", "生活", "休息", "娱乐", "运动"]
    static let dimensions = ["行动执行力", "注意力掌控", "挫折应对", "情绪调节", "身心照顾", "生活满意度"]
    static let prompts = ["今天值得肯定的事情", "今天遇到的主要障碍", "我如何应对困难", "明天希望做出的一项调整"]
}
