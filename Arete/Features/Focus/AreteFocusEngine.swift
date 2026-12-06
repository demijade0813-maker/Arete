import Foundation

extension AppContainer {
    var currentFocus: FocusSession? { data.sessions.last { $0.end == nil } }
    func elapsed(_ session: FocusSession) -> TimeInterval {
        guard let start = session.segmentStart, session.end == nil else { return session.accumulated }
        let delta: TimeInterval
        if let a = focusAnchor, a.id == session.id, a.wall == start {
            delta = clock.uptime - a.uptime
        } else { delta = clock.now.timeIntervalSince(start) }
        return min(session.target, session.accumulated + max(0, delta))
    }
    func startFocus(minutes: Int, block: UUID?, purpose: String? = nil, interventionID: UUID? = nil) throws {
        guard currentFocus == nil, (1...240).contains(minutes) else { throw AreteError.invalid("请先结束当前专注，时长范围是 1 至 240 分钟。") }
        let now = clock.now
        let session = FocusSession(blockID: block, start: now, target: Double(minutes * 60), segmentStart: now, purpose: purpose)
        try commit { j in
            if let interventionID {
                guard let index = j.interventions.firstIndex(where: { $0.id == interventionID && $0.actual == "仅查看" }) else { throw AreteError.invalid("这项建议已执行或过期。") }
                j.interventions[index].actual = "用户启动：" + (purpose ?? "五分钟启动")
            }
            if let block {
                guard let i = j.plans.firstIndex(where: { $0.blocks.contains { $0.id == block && $0.state.active } }),
                      let k = j.plans[i].blocks.firstIndex(where: { $0.id == block }) else { throw AreteError.invalid("关联任务已结项。") }
                j.plans[i].blocks[k].state = .running
                let snapshot = j.plans[i].blocks
                j.plans[i].changes.append(Revision(time: now, reason: "开始专注", blocks: snapshot))
            }
            j.sessions.append(session)
        }
        focusAnchor = (session.id, now, clock.uptime)
    }
    func pauseFocus(reason: String) throws {
        guard var session = currentFocus, session.segmentStart != nil else { return }
        session.accumulated = elapsed(session); session.segmentStart = nil
        session.pauses.append(PauseInterval(start: clock.now))
        session.interruption = reason
        try replaceFocus(session); focusAnchor = nil
    }
    func resumeFocus() throws {
        guard var session = currentFocus, session.segmentStart == nil, session.accumulated < session.target else { return }
        let now = clock.now
        if let i = session.pauses.indices.last { session.pauses[i].end = max(now, session.pauses[i].start) }
        session.segmentStart = now
        try replaceFocus(session); focusAnchor = (session.id, now, clock.uptime)
    }
    func finishFocus(result: String, reason: String) throws {
        guard var session = currentFocus else { return }
        let now = max(clock.now, session.start)
        session.accumulated = elapsed(session); session.segmentStart = nil; session.end = now
        session.result = result
        if !reason.isEmpty { session.interruption = reason }
        if let i = session.pauses.indices.last, session.pauses[i].end == nil { session.pauses[i].end = max(now, session.pauses[i].start) }
        try replaceFocus(session); focusAnchor = nil
    }
    private func replaceFocus(_ s: FocusSession) throws {
        try commit { j in
            guard let index = j.sessions.firstIndex(where: { $0.id == s.id }) else { throw AreteError.invalid("找不到本次专注。") }
            j.sessions[index] = s
        }
    }
}
