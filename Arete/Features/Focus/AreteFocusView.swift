import SwiftUI

struct FocusView: View {
    @Environment(AppContainer.self) var store
    @Environment(\.dismiss) var dismiss
    let blockID: UUID?
    @State private var minutes = 25
    @State private var reason = ""
    var body: some View {
        Form {
            if let s = store.currentFocus {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let remaining = Int(ceil(max(0, s.target - store.elapsed(s))))
                    VStack(alignment: .leading, spacing: 12) {
                        Text(remaining == 0 ? "时间到了，回看这段行动" : s.segmentStart == nil ? "已暂停" : "正在专注").font(.headline)
                        Text(String(format: "%02d:%02d", remaining / 60, remaining % 60)).font(.system(.largeTitle, design: .serif)).monospacedDigit()
                    }
                }
                TextField("中断原因（可选）", text: $reason)
                Button(s.segmentStart == nil ? "恢复" : "暂停") {
                    _ = store.attempt { if s.segmentStart == nil { try store.resumeFocus() } else { try store.pauseFocus(reason: reason) } }
                }
                Section("结束并确认实际情况") {
                    ForEach(s.purpose == "冲动延迟" ? ["完成等待", "仅启动计时器"] : ["已专注", "仅启动计时器"], id: \.self) { result in
                        Button(result) { if store.attempt({ try store.finishFocus(result: result, reason: reason) }) { dismiss() } }
                    }
                }
            } else {
                Stepper("专注 \(minutes) 分钟", value: $minutes, in: 1...240)
                Button("开始专注") { _ = store.attempt { try store.startFocus(minutes: minutes, block: blockID) } }
            }
        }.journalForm().navigationTitle("专注")
    }
}
