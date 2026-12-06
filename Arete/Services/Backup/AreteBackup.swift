import CryptoKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct AreteFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText, .plainText] }
    var bytes: Data
    init(_ data: Data = Data()) { bytes = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw AreteError.invalid("无法读取文件。") }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: bytes) }
}
struct BackupEnvelope: Codable {
    let product: String
    let format: Int
    let sha256: String
    let payload: Data
}
enum AreteBackup {
    static func encoder() -> JSONEncoder {
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]; return e
    }
    static func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
    static func encode(_ j: Journal) throws -> Data {
        let bytes = try encoder().encode(j)
        return try encoder().encode(BackupEnvelope(product: "Arete", format: 1, sha256: digest(bytes), payload: bytes))
    }
    static func decode(_ bytes: Data) throws -> Journal {
        guard bytes.count <= 64 * 1024 * 1024 else { throw AreteError.invalid("备份超过 64 MB。") }
        let e = try JSONDecoder().decode(BackupEnvelope.self, from: bytes)
        guard e.product == "Arete", e.format == 1, e.sha256 == digest(e.payload) else { throw AreteError.invalid("备份格式或完整性校验失败。") }
        let j = try JSONDecoder().decode(Journal.self, from: e.payload)
        try validate(j)
        return j
    }
    static func validate(_ j: Journal) throws {
        let p = j.preferences
        func validMinute(_ n: Int) -> Bool { (0..<1440).contains(n) }
        func unique<T: Hashable>(_ ids: [T]) -> Bool { Set(ids).count == ids.count }
        let blocks = j.plans.flatMap(\.blocks)
        let habits = Set(j.habits.map(\.id))
        let allIDs = Set(blocks.map(\.id))
        func validBlocks(_ values: [Block]) -> Bool {
            unique(values.map(\.id)) && values.allSatisfy {
                !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.end > $0.start && (1...3).contains($0.priority)
            }
        }
        func validSession(_ s: FocusSession) -> Bool {
            guard s.target > 0, s.target <= 14400, s.accumulated >= 0, s.accumulated <= s.target,
                  s.blockID.map(allIDs.contains) ?? true, (s.end ?? s.start) >= s.start,
                  s.end == nil || (s.result != nil && s.segmentStart == nil) else { return false }
            var last = s.start
            for (i, pause) in s.pauses.enumerated() {
                guard pause.start >= last else { return false }
                if let end = pause.end {
                    guard end >= pause.start, end <= (s.end ?? .distantFuture) else { return false }
                    last = end
                } else if i != s.pauses.count - 1 || s.end != nil || s.segmentStart != nil { return false }
            }
            return true
        }
        guard j.version == 1, (0...3).contains(p.level), [p.morning,p.evening,p.bedtime].allSatisfy(validMinute),
              (0...60).contains(p.before), (0...60).contains(p.followUp),
              (0...120).contains(p.bedtimeLead ?? 30), (1...60).contains(p.snoozeMinutes ?? 10),
              unique(j.plans.map(\.day)), unique(blocks.map(\.id)), unique(j.sessions.map(\.id)),
              unique(j.sleeps.map(\.id)), unique(j.habits.map(\.id)), unique(j.reviews.map(\.day)),
              unique(j.interventions.map(\.id)), unique(j.memories.map(\.id)), unique(j.patterns.map(\.id)),
              unique(j.templates.map(\.id)), unique(j.pool.map(\.id)), unique(j.signals.map(\.id)), unique(j.habitLogs.map(\.id)),
              j.plans.allSatisfy({ plan in validBlocks(plan.blocks) && validBlocks(plan.original ?? []) && unique(plan.changes.map(\.id)) && plan.changes.allSatisfy { validBlocks($0.blocks) } }),
              j.templates.allSatisfy({ validBlocks($0.blocks) }),
              j.patterns.allSatisfy({ validMinute($0.minute) && (0...7).contains($0.weekday) && $0.duration > 0 && $0.duration <= 1440 - $0.minute }),
              j.sleeps.allSatisfy({ $0.start < $0.end && ["在床","清醒","睡眠"].contains($0.kind) }),
              j.habitLogs.allSatisfy({ habits.contains($0.habit) && HabitEngine.states.contains($0.value) }),
              Dictionary(grouping: j.habitLogs, by: \.habit).values.allSatisfy({ unique($0.map(\.day)) }),
              j.habits.allSatisfy({ !$0.versions.isEmpty && $0.versions.allSatisfy { (0...7).contains($0.weekday) && ($0.reminder.map(validMinute) ?? true) } }),
              j.sessions.filter({ $0.end == nil }).count <= 1,
              j.sessions.allSatisfy(validSession),
              j.reviews.allSatisfy({ r in ([r.mood, r.energy].compactMap { $0 } + Array(r.ratings.values)).allSatisfy { (1...5).contains($0) } }) else {
            throw AreteError.invalid("备份中含有重复标识、无效区间或不完整的关联记录。")
        }
    }
    static func merge(_ local: Journal, imported: Journal) throws -> Journal {
        func union<T: Identifiable & Codable>(_ old: [T], _ new: [T]) throws -> [T] {
            let existing = Dictionary(uniqueKeysWithValues: old.map { ($0.id, $0) })
            var result = old
            for value in new {
                if let current = existing[value.id] {
                    guard try encoder().encode(current) == encoder().encode(value) else { throw AreteError.invalid("两份档案的同一记录有不同版本。请在空白安装中恢复此备份，以保留两份历史。") }
                } else { result.append(value) }
            }
            return result
        }
        var j = imported
        j.plans = try union(local.plans, j.plans); j.patterns = try union(local.patterns, j.patterns)
        j.pool = try union(local.pool, j.pool); j.templates = try union(local.templates, j.templates)
        j.sessions = try union(local.sessions, j.sessions); j.sleeps = try union(local.sleeps, j.sleeps)
        j.signals = try union(local.signals, j.signals); j.habits = try union(local.habits, j.habits)
        j.habitLogs = try union(local.habitLogs, j.habitLogs); j.reviews = try union(local.reviews, j.reviews)
        j.interventions = try union(local.interventions, j.interventions); j.memories = try union(local.memories, j.memories)
        try validate(j); return j
    }
}
enum AreteExport {
    static func csv(_ summaries: [DaySummary]) -> Data {
        let rows = summaries.map { s -> String in
            let numbers: [Double?] = [s.originalTotal.map(Double.init), s.originalTotal.map { _ in Double(s.originalDone) }, s.currentTotal.map(Double.init), s.currentTotal.map { _ in Double(s.currentDone) }, s.focus, s.sleep, s.review.mood.map(Double.init), s.review.energy.map(Double.init), Double(s.habits.total), Double(s.habits.done), s.review.entertainment.map(Double.init)]
            return ([s.civilDate] + numbers.map { $0.map { String($0) } ?? "" }).joined(separator: ",")
        }
        return Data((["day,original_count,original_done,current_count,current_done,focus_seconds,sleep_seconds,mood,energy,habits_due,habits_done,entertainment_minutes"] + rows).joined(separator: "\r\n").utf8)
    }
    static func markdown(_ summaries: [DaySummary]) -> Data {
        let sections = summaries.map { s in
            let notes = AreteCopy.prompts.compactMap { key in s.review.notes[key].map { "- \(key)：\($0)" } }
            return (["## \(s.day.formatted(date: .long, time: .omitted))", "",
                     "- 原始计划 \(DaySummary.rate(s.originalDone, s.originalTotal))",
                     "- 调整后计划 \(DaySummary.rate(s.currentDone, s.currentTotal))",
                     "- 专注 \(DaySummary.duration(s.focus))", "- 睡眠 \(DaySummary.duration(s.sleep))"] + notes).joined(separator: "\n")
        }
        return Data((["# Arete｜日臻"] + sections).joined(separator: "\n\n").utf8)
    }
}
