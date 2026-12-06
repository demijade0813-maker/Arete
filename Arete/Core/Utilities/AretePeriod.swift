import Foundation

enum Period: String, CaseIterable {
    case day = "日", week = "周", month = "月"
    func days(around date: Date, calendar: Calendar) -> [Date] {
        let component: Calendar.Component = self == .day ? .day : self == .week ? .weekOfYear : .month
        guard let interval = calendar.dateInterval(of: component, for: date) else { return [] }
        var result: [Date] = []
        var d = interval.start
        while d < interval.end {
            result.append(d)
            guard let next = calendar.date(byAdding: .day, value: 1, to: d), next > d else { break }
            d = next
        }
        return result
    }
}
