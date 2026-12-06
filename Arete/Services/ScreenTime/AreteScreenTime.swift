import Foundation

protocol ScreenTimeProviding { var supportsApplicationLimits: Bool { get } }
struct AreteScreenTime: ScreenTimeProviding { let supportsApplicationLimits = false }
