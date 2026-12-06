import Foundation
import HealthKit

protocol SleepProvider {
    var source: String { get }
    func records(from start: Date, to end: Date) async throws -> [SleepEntry]
}
struct ManualSleepProvider: SleepProvider {
    let source = "手动"
    let entries: [SleepEntry]
    func records(from start: Date, to end: Date) async throws -> [SleepEntry] {
        entries.filter { $0.source == source && $0.end > start && $0.start < end }
    }
}
struct ShortcutSleepProvider: SleepProvider {
    let source = "快捷指令"
    // Automation creates reference signals; only user-confirmed intervals become sleep.
    let entries: [SleepEntry]
    func records(from start: Date, to end: Date) async throws -> [SleepEntry] {
        entries.filter { $0.source == source && $0.confirmed && $0.end > start && $0.start < end }
    }
}
struct HealthKitSleepProvider: SleepProvider {
    let source = "健康"
    func records(from start: Date, to end: Date) async throws -> [SleepEntry] {
        #if ARETE_HEALTHKIT
        guard HKHealthStore.isHealthDataAvailable(), let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { throw AreteError.invalid("这台设备无法读取健康睡眠数据。") }
        let health = HKHealthStore()
        try await health.requestAuthorization(toShare: [], read: [type])
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, error in
                if let error { continuation.resume(throwing: error); return }
                let entries: [SleepEntry] = (samples as? [HKCategorySample] ?? []).compactMap { s in
                    let kind: String
                    switch HKCategoryValueSleepAnalysis(rawValue: s.value) {
                    case .inBed: kind = "在床"
                    case .awake: kind = "清醒"
                    case .asleepUnspecified, .asleepCore, .asleepDeep, .asleepREM: kind = "睡眠"
                    default: return nil
                    }
                    return SleepEntry(id: s.uuid, start: s.startDate, end: s.endDate, kind: kind, source: "健康 · " + s.sourceRevision.source.name, confirmed: false)
                }
                continuation.resume(returning: entries)
            }
            health.execute(query)
        }
        #else
        throw AreteError.invalid("当前安装使用手动睡眠记录。启用健康读取的安装步骤见安装指南。")
        #endif
    }
}
enum SleepMath {
    static func night(_ date: Date, calendar: Calendar) -> DateInterval {
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date)!
        return DateInterval(start: calendar.date(byAdding: .day, value: -1, to: noon)!, end: noon)
    }
    static func duration(_ entries: [SleepEntry], in window: DateInterval) -> TimeInterval? {
        let entries = entries.filter { $0.start < window.end && $0.end > window.start && $0.end > $0.start }
        guard entries.contains(where: { $0.kind == "睡眠" }) else { return nil }
        let boundaries = Set(entries.flatMap { [max($0.start, window.start), min($0.end, window.end)] }).sorted()
        return zip(boundaries, boundaries.dropFirst()).reduce(0) { total, pair in
            let active = entries.filter { $0.start <= pair.0 && $0.end >= pair.1 }
            let asleep = active.contains { $0.kind == "睡眠" && $0.confirmed } ||
                (active.contains { $0.kind == "睡眠" } && !active.contains { $0.kind == "清醒" })
            return total + (asleep ? pair.1.timeIntervalSince(pair.0) : 0)
        }
    }
}
extension AppContainer {
    func markSleep(_ kind: String, source: String) throws {
        try commit { $0.signals.append(SleepSignal(time: clock.now, kind: kind, source: source)) }
    }
    func saveSleep(_ entry: SleepEntry) throws {
        guard entry.start < entry.end, entry.end <= clock.now else { throw AreteError.invalid("结束时间须晚于开始时间，并且不晚于现在。") }
        try commit { j in j.sleeps.removeAll { $0.id == entry.id }; j.sleeps.append(entry) }
    }
    func importSleep(provider: any SleepProvider, window: DateInterval) async throws -> Int {
        let samples = try await provider.records(from: window.start, to: window.end)
        guard !samples.isEmpty else { return 0 }
        try commit { j in
            var ids = Set(j.sleeps.map(\.id))
            j.sleeps += samples.filter { $0.end > $0.start && ids.insert($0.id).inserted }
        }
        return samples.count
    }
}
