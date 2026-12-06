import Foundation

protocol AreteClock {
    var now: Date { get }
    var uptime: TimeInterval { get }
}
struct DeviceClock: AreteClock {
    var now: Date { Date() }
    var uptime: TimeInterval { ProcessInfo.processInfo.systemUptime }
}
