import Foundation
import Observation

@MainActor @Observable final class AppContainer {
    static let live: Result<AppContainer, Error> = Result {
        try AppContainer(repo: AreteRepository(memoryOnly: ProcessInfo.processInfo.arguments.contains("-AreteUITest")))
    }
    private(set) var data: Journal
    let repo: any JournalRepository
    let clock: any AreteClock
    let calendar: Calendar
    let notifications: any AreteNotifying
    let ai: any AIProvider
    var problem: String?
    @ObservationIgnored var focusAnchor: (id: UUID, wall: Date, uptime: TimeInterval)?
    init(repo: any JournalRepository, clock: any AreteClock = DeviceClock(), calendar: Calendar = .autoupdatingCurrent,
         notifications: (any AreteNotifying)? = nil, ai: any AIProvider = StrategyEngine()) throws {
        self.repo = repo
        self.clock = clock
        self.calendar = calendar
        self.notifications = notifications ?? NotificationService()
        self.ai = ai
        data = try repo.load()
        if let session = data.sessions.last(where: { $0.end == nil }), let start = session.segmentStart {
            let restored = min(max(0, session.target - session.accumulated), max(0, clock.now.timeIntervalSince(start)))
            focusAnchor = (session.id, start, clock.uptime - restored)
        }
    }
    var today: Date { calendar.startOfDay(for: clock.now) }
    func day(_ date: Date) -> Date { calendar.startOfDay(for: date) }
    func plan(_ date: Date) -> Plan {
        data.plans.first { calendar.isDate($0.day, inSameDayAs: date) } ?? Plan(day: day(date))
    }
    func review(_ date: Date) -> Review {
        data.reviews.first { calendar.isDate($0.day, inSameDayAs: date) } ?? Review(day: day(date))
    }
    @discardableResult func attempt(_ action: () throws -> Void) -> Bool {
        do { try action(); return true }
        catch { problem = error.localizedDescription; return false }
    }
    func commit(_ change: (inout Journal) throws -> Void) throws {
        var updated = data
        try change(&updated)
        try repo.save(updated)
        data = updated
        refreshNotifications()
    }
    func saveReview(_ review: Review) throws {
        try commit { j in j.reviews.removeAll { calendar.isDate($0.day, inSameDayAs: review.day) }; j.reviews.append(review) }
    }
    func refreshNotifications() {
        notifications.refresh(data, now: clock.now, calendar: calendar)
    }
}
