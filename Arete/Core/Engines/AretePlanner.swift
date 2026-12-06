import Foundation

enum Planner {
    static func validate(_ blocks: [Block], day: Date, calendar: Calendar) throws {
        let start = calendar.startOfDay(for: day)
        let end = calendar.date(byAdding: .day, value: 1, to: start)!
        for block in blocks {
            guard !block.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  block.start >= start, block.end <= end, block.start < block.end else {
                throw AreteError.invalid("请填写任务名称，并选择当天有效的起止时间。")
            }
        }
        let sorted = blocks.filter { $0.state != .cancelled && $0.state != .pooled }.sorted { $0.start < $1.start }
        for (first, second) in zip(sorted, sorted.dropFirst()) where first.end > second.start {
            throw AreteError.invalid("「\(first.title)」与「\(second.title)」在 \(second.start.formatted(date: .omitted, time: .shortened)) 重叠。")
        }
    }
    static func fixed(_ patterns: [Pattern], day: Date, calendar: Calendar) -> [Block] {
        patterns.filter { $0.weekday == 0 || $0.weekday == calendar.component(.weekday, from: day) }.compactMap { pattern in
            guard let start = calendar.date(bySettingHour: pattern.minute / 60, minute: pattern.minute % 60, second: 0, of: day),
                  let end = calendar.date(byAdding: .minute, value: pattern.duration, to: start) else { return nil }
            return Block(title: pattern.name, start: start, end: end, category: "生活", locked: true, fixedID: pattern.id)
        }
    }
}
extension AppContainer {
    func updatePlan(_ date: Date, reason: String, change: (inout Plan, inout Journal) throws -> Void) throws {
        var p = plan(date)
        try commit { j in
            try change(&p, &j)
            try Planner.validate(p.blocks, day: date, calendar: calendar)
            p.blocks.sort { $0.start < $1.start }
            p.changes.append(Revision(time: clock.now, reason: reason, blocks: p.blocks))
            j.plans.removeAll { calendar.isDate($0.day, inSameDayAs: date) }
            j.plans.append(p)
        }
    }
    func generateFixed(_ date: Date) throws {
        let existing = Set(plan(date).blocks.compactMap(\.fixedID))
        let additions = Planner.fixed(data.patterns, day: date, calendar: calendar).filter { !existing.contains($0.fixedID!) }
        if !additions.isEmpty { try updatePlan(date, reason: "生成固定日程") { p, _ in p.blocks += additions } }
    }
    func saveBlock(_ block: Block, on date: Date, confirmed: Bool, poolID: UUID? = nil) throws {
        try updatePlan(date, reason: "保存时间块") { p, j in
            if let i = p.blocks.firstIndex(where: { $0.id == block.id }) {
                guard p.blocks[i].state.active, p.blocks[i].state == block.state else { throw AreteError.invalid("任务执行状态已经改变，请重新打开时间块。") }
                if p.blocks[i].locked && p.blocks[i] != block && !confirmed { throw AreteError.invalid("请先确认更改锁定日程。") }
                p.blocks[i] = block
            } else { p.blocks.append(block) }
            if let poolID { j.pool.removeAll { $0.id == poolID } }
        }
    }
    func confirmPlan(_ date: Date) throws {
        try generateFixed(date)
        guard plan(date).original == nil else { return }
        try updatePlan(date, reason: "确认原始计划") { p, _ in
            p.original = p.blocks.filter { $0.state != .cancelled && $0.state != .pooled }
        }
    }
    func changeState(_ block: Block, date: Date, state: BlockState) throws {
        try updatePlan(date, reason: state.rawValue) { p, j in
            guard let i = p.blocks.firstIndex(where: { $0.id == block.id }), p.blocks[i].state.active else { throw AreteError.invalid("该任务已结项，执行结果保留在档案中。") }
            p.blocks[i].state = state
            if state == .pooled { j.pool.append(PoolItem(name: block.title, category: block.category)) }
        }
    }
    func copyBlocks(_ source: [Block], to date: Date) throws {
        let items = source.filter { $0.fixedID == nil && $0.state != .cancelled && $0.state != .pooled }
        guard !items.isEmpty else { throw AreteError.invalid("没有可以复制的时间块。") }
        try updatePlan(date, reason: "应用计划副本") { p, _ in
            for old in items {
                let offset = calendar.dateComponents([.day], from: day(old.start), to: day(date)).day!
                var b = old
                b.id = UUID(); b.state = .planned
                b.start = calendar.date(byAdding: .day, value: offset, to: old.start)!
                b.end = calendar.date(byAdding: .day, value: offset, to: old.end)!
                p.blocks.append(b)
            }
        }
    }
    func reorder(_ source: Block, before target: Block, day date: Date) throws {
        guard source.id != target.id else { return }
        try updatePlan(date, reason: "拖拽调整顺序") { p, _ in
            let sorted = p.blocks.filter { $0.state != .cancelled && $0.state != .pooled }.sorted { $0.start < $1.start }
            guard let a = sorted.firstIndex(of: source), let b = sorted.firstIndex(of: target) else { return }
            var group = Array(sorted[min(a,b)...max(a,b)])
            guard group.allSatisfy({ !$0.locked && $0.state == .planned }) else {
                throw AreteError.invalid("这段时间包含锁定或已经执行的任务。请进入编辑页单独确认。")
            }
            var cursor = group[0].start
            let gaps = zip(group, group.dropFirst()).map { $1.start.timeIntervalSince($0.end) }
            group.removeAll { $0.id == source.id }
            group.insert(source, at: a < b ? group.count : 0)
            for (index, var item) in group.enumerated() {
                let duration = item.end.timeIntervalSince(item.start)
                item.start = cursor; item.end = cursor.addingTimeInterval(duration)
                p.blocks[p.blocks.firstIndex { $0.id == item.id }!] = item
                cursor = item.end.addingTimeInterval(index < gaps.count ? gaps[index] : 0)
            }
        }
    }
}
