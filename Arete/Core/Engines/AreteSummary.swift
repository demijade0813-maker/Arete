import Foundation

struct DaySummary: Identifiable {
    let day: Date
    let civilDate: String
    var id: Date { day }
    let originalDone: Int
    let originalTotal: Int?
    let currentDone: Int
    let currentTotal: Int?
    let partial: Int
    let focus: Double?
    let interruptions: Int?
    let sleep: Double?
    let habits: (done: Int, total: Int)
    let review: Review
    init(_ j: Journal, date: Date, calendar c: Calendar) {
        let day = c.startOfDay(for: date)
        self.day = day
        let parts = c.dateComponents([.year, .month, .day], from: day)
        civilDate = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        let plan = j.plans.first { c.isDate($0.day, inSameDayAs: date) }
        let current = plan?.blocks.filter { $0.state != .pooled && $0.state != .cancelled } ?? []
        let doneIDs = Set(current.filter { $0.state == .done }.map(\.id))
        originalDone = plan?.original?.filter { doneIDs.contains($0.id) }.count ?? 0
        originalTotal = plan?.original?.count
        currentDone = doneIDs.count; currentTotal = plan == nil ? nil : current.count
        partial = current.filter { $0.state == .partial }.count
        let next = c.date(byAdding: .day, value: 1, to: day)!
        let sessions = j.sessions.filter { $0.start < next && ($0.end ?? .distantFuture) >= day }
        let finished = sessions.filter { $0.end != nil }
        focus = finished.isEmpty ? nil : finished.reduce(0.0) { total, s in
            guard s.result == "已专注", let end = s.end else { return total }
            var remaining = s.accumulated
            var cursor = s.start
            var seconds = 0.0
            func segment(to stop: Date) {
                let duration = min(max(0, stop.timeIntervalSince(cursor)), remaining)
                let actualEnd = cursor.addingTimeInterval(duration)
                seconds += max(0, min(next, actualEnd).timeIntervalSince(max(day, cursor)))
                remaining -= duration
            }
            for pause in s.pauses { segment(to: pause.start); cursor = pause.end ?? end }
            segment(to: end)
            return total + seconds
        }
        interruptions = sessions.isEmpty ? nil : sessions.flatMap(\.pauses).filter { c.isDate($0.start, inSameDayAs: day) }.count
        sleep = SleepMath.duration(j.sleeps, in: SleepMath.night(date, calendar: c))
        habits = HabitEngine.counts(j, day: day, calendar: c)
        review = j.reviews.first { c.isDate($0.day, inSameDayAs: date) } ?? Review(day: day)
    }
    static func rate(_ done: Int, _ total: Int?) -> String {
        guard let total else { return "未记录" }
        guard total > 0 else { return "不适用" }
        return "\(done)/\(total) · \(Int((Double(done) / Double(total) * 100).rounded()))%"
    }
    static func duration(_ seconds: TimeInterval?) -> String {
        guard let seconds else { return "未记录" }
        let m = Int(seconds) / 60
        return m >= 60 ? "\(m / 60) 小时 \(m % 60) 分钟" : "\(m) 分钟"
    }
}
