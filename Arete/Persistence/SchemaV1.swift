import SwiftData
import Foundation

enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Entry.self] }
    @Model final class Entry {
        @Attribute(.unique) var key: String
        var payload: Data
        init(payload: Data) {
            key = "journal"
            self.payload = payload
        }
    }
}
