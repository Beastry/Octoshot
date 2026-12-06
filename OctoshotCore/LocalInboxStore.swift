import Foundation

public struct LocalInboxRecord: Codable, Identifiable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case link
        case note
    }

    public let id: UUID
    public let kind: Kind
    public let text: String
    public let createdAt: Date

    public var url: URL? {
        kind == .link ? URL(string: text) : nil
    }
}

public enum LocalInboxStoreError: Error {
    case invalidLink
    case emptyNote
    case notFound
}

public struct LocalInboxStore: Sendable {
    public static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Octoshot/Inbox", isDirectory: true)
    }

    public let directory: URL

    public init(directory: URL = LocalInboxStore.defaultDirectory) {
        self.directory = directory
    }

    private var fileURL: URL { directory.appendingPathComponent("items.json") }

    public func load() throws -> [LocalInboxRecord] {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }
        return try JSONDecoder().decode([LocalInboxRecord].self, from: data)
            .sorted {
                if $0.createdAt != $1.createdAt { return $0.createdAt > $1.createdAt }
                return $0.id.uuidString < $1.id.uuidString
            }
    }

    @discardableResult
    public func addLink(_ text: String, createdAt: Date = Date()) throws -> LocalInboxRecord {
        try add(kind: .link, text: validatedLink(text), createdAt: createdAt)
    }

    private func validatedLink(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
              let host = url.host, !host.isEmpty,
              !trimmed.contains(where: { $0.isWhitespace }) else {
            throw LocalInboxStoreError.invalidLink
        }
        return url.absoluteString
    }

    @discardableResult
    public func addNote(_ text: String, createdAt: Date = Date()) throws -> LocalInboxRecord {
        try add(kind: .note, text: validatedNote(text), createdAt: createdAt)
    }

    private func validatedNote(_ text: String) throws -> String {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw LocalInboxStoreError.emptyNote
        }
        return text
    }

    @discardableResult
    public func update(id: UUID, text: String) throws -> LocalInboxRecord {
        var records = try load()
        guard let index = records.firstIndex(where: { $0.id == id }) else {
            throw LocalInboxStoreError.notFound
        }
        let original = records[index]
        let validatedText: String
        switch original.kind {
        case .link: validatedText = try validatedLink(text)
        case .note: validatedText = try validatedNote(text)
        }
        let record = LocalInboxRecord(
            id: original.id, kind: original.kind, text: validatedText, createdAt: original.createdAt
        )
        records[index] = record
        try save(records)
        return record
    }

    public func delete(id: UUID) throws {
        try save(load().filter { $0.id != id })
    }

    private func add(kind: LocalInboxRecord.Kind, text: String, createdAt: Date) throws -> LocalInboxRecord {
        var records = try load()
        let record = LocalInboxRecord(id: UUID(), kind: kind, text: text, createdAt: createdAt)
        records.append(record)
        try save(records)
        return record
    }

    private func save(_ records: [LocalInboxRecord]) throws {
        let data = try JSONEncoder().encode(records)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }
}
