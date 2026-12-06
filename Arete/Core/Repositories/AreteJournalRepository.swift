import Foundation

@MainActor protocol JournalRepository {
    func load() throws -> Journal
    func save(_ journal: Journal) throws
}
