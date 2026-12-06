import Foundation
import XCTest
@testable import OctoshotCore

final class LocalInboxStoreTests: XCTestCase {
    func testTextFilterMatchesCaseInsensitiveSubstring() {
        XCTAssertTrue(LocalInboxTextFilter.matches("https://example.com", query: "ExAm"))
        XCTAssertFalse(LocalInboxTextFilter.matches("https://example.com", query: "missing"))
    }

    func testEmptyTextFilterReturnsAllItemsInOriginalOrder() {
        let items = ["newest note", "Screenshot-2026-12-06.png", "https://example.com"]
        XCTAssertEqual(LocalInboxTextFilter.filter(items: items, query: "", text: { $0 }), items)
        XCTAssertTrue(LocalInboxTextFilter.matches("", query: ""))
        XCTAssertEqual(LocalInboxTextFilter.filter(items: [String](), query: "note", text: { $0 }), [])
    }

    func testTextFilterMatchesNoteBody() throws {
        try withStore { store in
            let note = try store.addNote("研究笔记\nSecond LINE with details")
            _ = try store.addLink("https://example.com")
            XCTAssertEqual(LocalInboxTextFilter.filter(items: try store.load(), query: "line WITH", text: { $0.text }), [note])
        }
    }

    func testTextFilterMatchesLinkURL() throws {
        try withStore { store in
            let link = try store.addLink("https://example.com/Papers?q=one#abstract")
            _ = try store.addNote("unrelated note")
            XCTAssertEqual(LocalInboxTextFilter.filter(items: try store.load(), query: "PAPERS?q=one", text: { $0.text }), [link])
        }
    }

    func testTextFilterMatchesScreenshotFilename() {
        let filenames = ["Screenshot-2026-12-06.PNG", "other.png"]
        XCTAssertEqual(LocalInboxTextFilter.filter(items: filenames, query: "SHOT-2026", text: { $0 }), [filenames[0]])
    }

    func testTextFilterPreservesChronologyAndDoesNotWriteQuery() throws {
        try withStore { store in
            let older = try store.addNote("Example note", createdAt: Date(timeIntervalSince1970: 10))
            _ = try store.addNote("unrelated", createdAt: Date(timeIntervalSince1970: 20))
            let newer = try store.addLink("https://example.com", createdAt: Date(timeIntervalSince1970: 30))
            let fileURL = store.directory.appendingPathComponent("items.json")
            let originalData = try Data(contentsOf: fileURL)
            let records = try store.load()
            XCTAssertEqual(LocalInboxTextFilter.filter(items: records, query: "EXAMPLE", text: { $0.text }), [newer, older])
            XCTAssertEqual(LocalInboxTextFilter.filter(items: records, query: "memory-only-query", text: { $0.text }), [])
            XCTAssertEqual(LocalInboxTextFilter.filter(items: records, query: "", text: { $0.text }), records)
            XCTAssertEqual(try Data(contentsOf: fileURL), originalData)
            XCTAssertEqual(try LocalInboxStore(directory: store.directory).load(), records)
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: store.directory.path), ["items.json"])
        }
    }

    private func withStore(_ body: (LocalInboxStore) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(LocalInboxStore(directory: directory))
    }

    func testEmptyStoreDoesNotCreateFiles() throws {
        try withStore { store in
            XCTAssertEqual(try store.load(), [])
            XCTAssertFalse(FileManager.default.fileExists(atPath: store.directory.path))
        }
    }

    func testAddLinkAndNotePersistAcrossRelaunch() throws {
        try withStore { store in
            let link = try store.addLink("  https://example.com/paper?q=one#abstract\n")
            let text = "完整笔记 🐙\nSecond line\n" + String(repeating: "Long note. ", count: 100)
            let note = try store.addNote(text)
            XCTAssertEqual(link.kind, .link)
            XCTAssertEqual(link.url?.absoluteString, "https://example.com/paper?q=one#abstract")
            XCTAssertEqual(note.kind, .note)
            XCTAssertNil(note.url)
            XCTAssertEqual(note.text, text)
            XCTAssertNotEqual(link.id, note.id)
            let disk = try Data(contentsOf: store.directory.appendingPathComponent("items.json"))
            XCTAssertEqual(try JSONDecoder().decode([LocalInboxRecord].self, from: disk).count, 2)
            let reopened = LocalInboxStore(directory: store.directory)
            XCTAssertEqual(try reopened.load(), try store.load())
        }
    }

    func testNewestFirstRegardlessOfInsertionOrder() throws {
        try withStore { store in
            let middle = try store.addNote("middle", createdAt: Date(timeIntervalSince1970: 20))
            let newest = try store.addLink("http://example.com", createdAt: Date(timeIntervalSince1970: 30))
            let oldest = try store.addNote("oldest", createdAt: Date(timeIntervalSince1970: 10))
            XCTAssertEqual(try store.load().map(\.id), [newest.id, middle.id, oldest.id])
            XCTAssertEqual(try LocalInboxStore(directory: store.directory).load().map(\.id),
                           [newest.id, middle.id, oldest.id])
        }
    }

    func testDeleteOnlyRemovesSelectedRecordAndPersists() throws {
        try withStore { store in
            let link = try store.addLink("https://example.com")
            let note = try store.addNote("keep this")
            let unrelated = store.directory.appendingPathComponent("unrelated.txt")
            try Data("untouched".utf8).write(to: unrelated)
            let secondStore = LocalInboxStore(directory: store.directory)
            try secondStore.delete(id: link.id)
            XCTAssertEqual(try store.load(), [note])
            XCTAssertEqual(try Data(contentsOf: unrelated), Data("untouched".utf8))
            try store.delete(id: UUID())
            XCTAssertEqual(try secondStore.load(), [note])
            try store.delete(id: note.id)
            XCTAssertEqual(try LocalInboxStore(directory: store.directory).load(), [])
        }
    }

    func testInvalidInputDoesNotMutateStore() throws {
        try withStore { store in
            let note = try store.addNote("keep")
            for invalid in ["", "example.com", "https://", "https://exa mple.com", "file:///tmp/test", "javascript:alert(1)"] {
                XCTAssertThrowsError(try store.addLink(invalid))
            }
            XCTAssertThrowsError(try store.addNote(" \n\t"))
            XCTAssertEqual(try store.load(), [note])
        }
    }

    func testCorruptFileIsNotSilentlyOverwritten() throws {
        try withStore { store in
            try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
            let file = store.directory.appendingPathComponent("items.json")
            let corrupt = Data("not JSON".utf8)
            try corrupt.write(to: file)
            XCTAssertThrowsError(try store.load())
            XCTAssertThrowsError(try store.addNote("new"))
            XCTAssertThrowsError(try store.delete(id: UUID()))
            XCTAssertEqual(try Data(contentsOf: file), corrupt)
        }
    }

    func testWriteFailureIsReported() throws {
        try withStore { store in
            try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
            let blocker = store.directory.appendingPathComponent("blocker")
            try Data().write(to: blocker)
            let unwritable = LocalInboxStore(directory: blocker.appendingPathComponent("Inbox"))
            XCTAssertThrowsError(try unwritable.addNote("cannot save"))
        }
    }
}
