import Foundation
import SwiftData

@MainActor final class AreteRepository: JournalRepository {
    let container: ModelContainer
    init(memoryOnly: Bool = false, url: URL? = nil) throws {
        let schema = Schema(versionedSchema: SchemaV1.self)
        let config = url.map { ModelConfiguration(schema: schema, url: $0, cloudKitDatabase: .none) }
            ?? ModelConfiguration(schema: schema, isStoredInMemoryOnly: memoryOnly, cloudKitDatabase: .none)
        container = try ModelContainer(for: schema, migrationPlan: AreteMigrationPlan.self, configurations: [config])
    }
    func load() throws -> Journal {
        guard let row = try container.mainContext.fetch(FetchDescriptor<SchemaV1.Entry>()).first else { return Journal() }
        let journal = try JSONDecoder().decode(Journal.self, from: row.payload)
        guard journal.version == 1 else { throw AreteError.invalid("此档案需要更新版本的 Arete。") }
        return journal
    }
    func save(_ journal: Journal) throws {
        let data = try JSONEncoder().encode(journal)
        let context = container.mainContext
        do {
            if let entry = try context.fetch(FetchDescriptor<SchemaV1.Entry>()).first {
                entry.payload = data
            } else { context.insert(SchemaV1.Entry(payload: data)) }
            try context.save()
        } catch { context.rollback(); throw error }
    }
}
