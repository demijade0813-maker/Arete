import XCTest
import SwiftData
@testable import Arete

@MainActor final class TestRepository: JournalRepository {
    var journal = Journal()
    var fail = false
    func load() throws -> Journal { journal }
    func save(_ journal: Journal) throws {
        if fail { throw AreteError.invalid("模拟写入失败") }
        self.journal = journal
    }
}
final class TestClock: AreteClock {
    var now = Date(timeIntervalSince1970: 1_735_718_400)
    var uptime = 100.0
    func advance(_ seconds: Double) { now = now.addingTimeInterval(seconds); uptime += seconds }
}
@MainActor final class TestNotifications: AreteNotifying {
    var allowed = true
    var pending: [Notice] = []
    func authorize() async throws -> Bool { allowed }
    func statusDescription() async -> String { allowed ? "已允许" : "系统已关闭" }
    func refresh(_ journal: Journal, now: Date, calendar: Calendar) {
        pending = allowed ? NoticePlanner.notices(journal, now: now, calendar: calendar) : []
    }
}
struct EmptySleep: SleepProvider {
    let source = "健康"
    func records(from start: Date, to end: Date) async throws -> [SleepEntry] { [] }
}
@MainActor final class AreteTests: XCTestCase {
    func setupStore() throws -> (AppContainer, TestRepository, TestClock, TestNotifications) {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!
        let r = TestRepository(), clock = TestClock(), n = TestNotifications()
        return (try AppContainer(repo: r, clock: clock, calendar: c, notifications: n), r, clock, n)
    }
    func testMorningRouteOncePerDayWithoutCreatingRecords() throws {
        let (s, _, clock, _) = try setupStore()
        let router = AppRouter()
        router.morningIfNeeded(s); XCTAssertTrue(router.paths.isEmpty)
        try s.commit { $0.preferences.onboarded = true }
        router.morningIfNeeded(s); router.morningIfNeeded(s)
        XCTAssertEqual(router.paths[.today], [.morning]); XCTAssertTrue(s.data.plans.isEmpty)
        try s.confirmPlan(s.today)
        let relaunched = AppRouter(); relaunched.morningIfNeeded(s)
        XCTAssertTrue(relaunched.paths.isEmpty)
        clock.advance(86400); relaunched.morningIfNeeded(s)
        XCTAssertEqual(relaunched.paths[.today], [.morning])
    }
    func testConflictLockAndSnapshotsAreTransactional() throws {
        let (s,r,_,_) = try setupStore()
        try s.commit { $0.patterns = [Pattern(name: "课", minute: 540, duration: 30, weekday: 0)] }
        try s.generateFixed(s.today); try s.generateFixed(s.today); try s.confirmPlan(s.today)
        let original = try XCTUnwrap(s.plan(s.today).blocks.first)
        XCTAssertEqual(s.plan(s.today).blocks.count, 1)
        var other = original; other.id = UUID()
        XCTAssertThrowsError(try s.saveBlock(other, on: s.today, confirmed: true))
        var moved = original; moved.start = original.end; moved.end = original.end.addingTimeInterval(900)
        XCTAssertThrowsError(try s.saveBlock(moved, on: s.today, confirmed: false))
        try s.saveBlock(moved, on: s.today, confirmed: true)
        XCTAssertEqual(s.plan(s.today).original, [original])
        XCTAssertEqual(s.plan(s.today).blocks, [moved])
        XCTAssertEqual(s.plan(s.today).changes.count, 3)
        r.fail = true
        XCTAssertThrowsError(try s.changeState(moved, date: s.today, state: .done))
        XCTAssertEqual(s.plan(s.today).blocks.first?.state, .planned)
    }
    func testModifiedPlanReplacesPendingActionsAndRevocationClears() async throws {
        let (s,_,clock,n) = try setupStore()
        let start = clock.now.addingTimeInterval(1800)
        var b = Block(title: "阅读", start: start, end: start.addingTimeInterval(1800))
        try s.commit { $0.preferences.reminders = true; $0.preferences.level = 2 }
        try s.saveBlock(b, on: s.today, confirmed: false)
        let old = n.pending.filter { $0.block == b.id }
        XCTAssertEqual(old.count, 3)
        b.start = b.start.addingTimeInterval(300)
        try s.saveBlock(b, on: s.today, confirmed: false)
        let next = n.pending.filter { $0.block == b.id }
        XCTAssertEqual(Set(old.map(\.id)), Set(next.map(\.id)))
        XCTAssertTrue(next.allSatisfy { !old.contains($0) })
        let router = AppRouter()
        s.handle(OpenEvent(target: "task", action: "adjust", block: b.id), router: router)
        XCTAssertEqual(router.paths[.schedule]?.last, .edit(s.today,b.id))
        s.handle(OpenEvent(target: "task", action: "start", block: b.id), router: router)
        XCTAssertNotNil(s.currentFocus); XCTAssertFalse(n.pending.contains { $0.block == b.id })
        n.allowed = false; await s.requestNotifications()
        XCTAssertTrue(n.pending.isEmpty); XCTAssertNotNil(s.problem)
    }
    func testFocusPauseRelaunchAndOnlyConfirmedMinutesCount() throws {
        let (s,r,clock,n) = try setupStore()
        try s.startFocus(minutes: 5, block: nil)
        clock.advance(45); try s.pauseFocus(reason: "门铃")
        clock.advance(90)
        let reopened = try AppContainer(repo: r, clock: clock, calendar: s.calendar, notifications: n)
        XCTAssertEqual(reopened.elapsed(try XCTUnwrap(reopened.currentFocus)), 45)
        try reopened.resumeFocus(); clock.advance(30)
        let active = try AppContainer(repo: r, clock: clock, calendar: s.calendar, notifications: n)
        XCTAssertEqual(active.elapsed(try XCTUnwrap(active.currentFocus)), 75)
        try active.finishFocus(result: "已专注", reason: "")
        try active.startFocus(minutes: 2, block: nil); clock.advance(60); try active.finishFocus(result: "仅启动计时器", reason: "")
        let summary = DaySummary(active.data, date: clock.now, calendar: s.calendar)
        XCTAssertEqual(summary.focus, 75); XCTAssertEqual(summary.interruptions, 1)
    }
    func testFocusDeadlineAndMonotonicClock() throws {
        let (s,_,clock,_) = try setupStore()
        try s.startFocus(minutes: 1, block: nil)
        clock.uptime += 20; clock.now = clock.now.addingTimeInterval(3600)
        XCTAssertEqual(s.elapsed(try XCTUnwrap(s.currentFocus)), 20)
        clock.uptime += 200
        XCTAssertEqual(s.elapsed(try XCTUnwrap(s.currentFocus)), 60)
    }
    func testSleepOvernightOverlapsAndEmptyRead() async throws {
        let (s,_,_,_) = try setupStore()
        let midnight = s.today
        let first = SleepEntry(start: midnight.addingTimeInterval(-3600), end: midnight.addingTimeInterval(7200), kind: "睡眠", source: "手环", confirmed: false)
        var second = first; second.id = UUID(); second.start = midnight
        var awake = second; awake.kind = "清醒"; awake.end = midnight.addingTimeInterval(600)
        let window = SleepMath.night(midnight, calendar: s.calendar)
        XCTAssertEqual(SleepMath.duration([first,second,awake], in: window), 10200)
        XCTAssertNil(SleepMath.duration([awake], in: window))
        let count = try await s.importSleep(provider: EmptySleep(), window: window)
        XCTAssertEqual(count, 0); XCTAssertTrue(s.data.sleeps.isEmpty)
    }
    func testHabitApplicabilityAndHistoryAcrossPause() throws {
        let (s,_,clock,_) = try setupStore()
        let previous = s.today
        var v = HabitVersion(from: previous, name: "出门走走")
        try s.saveHabit(id: nil, version: v)
        let id = try XCTUnwrap(s.data.habits.first?.id)
        try s.recordHabit(id, value: "不适用")
        XCTAssertEqual(HabitEngine.counts(s.data, day: previous, calendar: s.calendar).total, 0)
        try s.recordHabit(id, value: "已完成")
        clock.advance(86400); v.from = s.today; v.status = "暂停"
        try s.saveHabit(id: id, version: v)
        XCTAssertEqual(HabitEngine.counts(s.data, day: previous, calendar: s.calendar).done, 1)
        XCTAssertEqual(HabitEngine.counts(s.data, day: s.today, calendar: s.calendar).total, 0)
    }
    func testOfflineAdviceConsentAndPause() throws {
        let (s,_,_,n) = try setupStore()
        try s.commit { $0.preferences.persona = "严格型"; $0.preferences.reminders = true }
        let context = AriContext(prompt: "我想玩手机", mood: nil, energy: 1)
        let a = try StrategyEngine().advice(context: context, preferences: s.data.preferences)
        XCTAssertEqual(a.persona, "温柔型"); XCTAssertEqual(a.recommended_action, "休息恢复")
        XCTAssertThrowsError(try PermissionGuard.check(.schedule, prefs: s.data.preferences, confirmed: true, executing: true))
        var forged = a; forged.recommended_action = "删除历史"
        XCTAssertThrowsError(try AdviceSchema.decode(JSONEncoder().encode(forged), prefs: s.data.preferences))
        try s.commit { $0.preferences.paused = true }
        XCTAssertTrue(n.pending.isEmpty)
        XCTAssertThrowsError(try StrategyEngine().advice(context: context, preferences: s.data.preferences))
    }
    func testBackupRoundTripTamperAndConflict() throws {
        let (s,_,_,_) = try setupStore()
        try s.commit { $0.pool = [PoolItem(name: "写信")] }
        let bytes = try AreteBackup.encode(s.data)
        let restored = try AreteBackup.decode(bytes)
        XCTAssertEqual(restored.pool.first?.name, "写信")
        XCTAssertEqual(try AreteBackup.merge(s.data, imported: restored).pool.count, 1)
        var conflict = restored; conflict.pool[0].name = "不同内容"
        XCTAssertThrowsError(try AreteBackup.merge(s.data, imported: conflict))
        let envelope = try JSONDecoder().decode(BackupEnvelope.self, from: bytes)
        let bad = BackupEnvelope(product: "Arete", format: 1, sha256: envelope.sha256, payload: Data())
        XCTAssertThrowsError(try AreteBackup.decode(JSONEncoder().encode(bad)))
    }
    func testSwiftDataV1RepositoryAndMigrationRegistration() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Arete.store")
        var j = Journal(); j.preferences.goal = "规律生活"
        try AreteRepository(url: url).save(j)
        XCTAssertEqual(try AreteRepository(url: url).load().preferences.goal, "规律生活")
        XCTAssertEqual(AreteMigrationPlan.schemas.count, 1)
        XCTAssertTrue(AreteMigrationPlan.stages.isEmpty)
    }
    func testEmptySummaryAndExports() throws {
        let (s,_,_,_) = try setupStore()
        let summary = DaySummary(s.data, date: s.today, calendar: s.calendar)
        XCTAssertNil(summary.originalTotal); XCTAssertNil(summary.focus); XCTAssertNil(summary.sleep)
        XCTAssertEqual(DaySummary.rate(0,0), "不适用")
        XCTAssertTrue(String(decoding: AreteExport.csv([summary]), as: UTF8.self).contains("focus_seconds"))
        XCTAssertTrue(String(decoding: AreteExport.markdown([summary]), as: UTF8.self).contains("未记录"))
    }
    func testPostponeConflictPreservesBothDaysAndHistory() throws {
        let (s, _, clock, _) = try setupStore()
        let day = s.today, next = s.calendar.date(byAdding: .day, value: 1, to: day)!
        let block = Block(title: "练习", start: clock.now, end: clock.now.addingTimeInterval(900))
        try s.saveBlock(block, on: day, confirmed: false)
        try s.confirmPlan(day)
        try s.copyBlocks([block], to: next)
        XCTAssertThrowsError(try s.postpone(block, on: day, confirmed: false))
        XCTAssertEqual(s.plan(day).blocks, [block])
        try s.changeState(try XCTUnwrap(s.plan(next).blocks.first), date: next, state: .pooled)
        try s.postpone(block, on: day, confirmed: false)
        XCTAssertEqual(s.plan(day).original, [block])
        XCTAssertEqual(s.plan(day).blocks.first?.state, .cancelled)
        XCTAssertEqual(s.plan(next).blocks.filter { $0.state == .planned }.count, 1)
        XCTAssertEqual(s.data.pool.count, 1)
    }
    func testUnauthorizedContextRemainsPrivateAndUnknownPromptsClarify() throws {
        let (s, _, _, _) = try setupStore()
        var review = s.review(s.today); review.mood = 1
        try s.saveReview(review)
        let privateContext = ContextCollector.collect("今天", journal: s.data, date: s.today, calendar: s.calendar)
        XCTAssertNil(privateContext.mood)
        let initial = try StrategyEngine().advice(context: privateContext, preferences: s.data.preferences)
        XCTAssertEqual(initial.recommended_action, "澄清情况")
        try s.commit { $0.preferences.contextConsent = true }
        let allowed = ContextCollector.collect("今天", journal: s.data, date: s.today, calendar: s.calendar)
        XCTAssertEqual(try StrategyEngine().advice(context: allowed, preferences: s.data.preferences).recommended_action, "休息恢复")
    }
    func testProviderFailureFallsBackToLocalRule() async throws {
        struct Offline: AIProvider {
            func advice(context: AriContext, preferences: Preferences) async throws -> Advice { throw URLError(.notConnectedToInternet) }
        }
        let store = try AppContainer(repo: TestRepository(), notifications: TestNotifications(), ai: Offline())
        let id = try await store.respond(to: "我真的很累")
        let log = try XCTUnwrap(store.data.interventions.first { $0.id == id })
        XCTAssertEqual(log.advice.recommended_action, "休息恢复")
    }
    func testDeniedHealthErrorLeavesExistingDataUntouched() async throws {
        struct Denied: SleepProvider {
            let source = "健康"
            func records(from start: Date, to end: Date) async throws -> [SleepEntry] { throw AreteError.invalid("不可读取") }
        }
        let (s, _, clock, _) = try setupStore()
        try s.saveSleep(SleepEntry(start: clock.now.addingTimeInterval(-3600), end: clock.now, kind: "睡眠", source: "手动", confirmed: true))
        do {
            _ = try await s.importSleep(provider: Denied(), window: SleepMath.night(s.today, calendar: s.calendar))
            XCTFail("预期读取失败")
        } catch { XCTAssertEqual(s.data.sleeps.count, 1) }
    }
}
