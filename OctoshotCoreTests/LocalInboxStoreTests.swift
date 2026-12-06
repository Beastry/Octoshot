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

    func testUpdateLinkAndNotePersistWithoutChangingIdentityOrChronology() throws {
        try withStore { store in
            let link = try store.addLink("https://example.com/old", createdAt: Date(timeIntervalSince1970: 10))
            let note = try store.addNote("old note", createdAt: Date(timeIntervalSince1970: 20))
            let newest = try store.addNote("leave unchanged", createdAt: Date(timeIntervalSince1970: 30))
            let updatedLink = try store.update(id: link.id, text: "  http://example.org/new?q=one#section\n")
            let newText = "  修改后的笔记 🐙\nSecond line\n"
            let updatedNote = try store.update(id: note.id, text: newText)
            XCTAssertEqual(updatedLink.text, "http://example.org/new?q=one#section")
            XCTAssertEqual(updatedLink.url?.absoluteString, updatedLink.text)
            XCTAssertEqual(updatedNote.text, newText)
            XCTAssertNil(updatedNote.url)
            for (original, updated) in [(link, updatedLink), (note, updatedNote)] {
                XCTAssertEqual(updated.id, original.id)
                XCTAssertEqual(updated.kind, original.kind)
                XCTAssertEqual(updated.createdAt, original.createdAt)
            }
            let reopened = try LocalInboxStore(directory: store.directory).load()
            XCTAssertEqual(reopened, [newest, updatedNote, updatedLink])
            let data = try Data(contentsOf: store.directory.appendingPathComponent("items.json"))
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
            XCTAssertEqual(json.count, 3)
            for record in json {
                XCTAssertEqual(Set(record.keys), Set(["id", "kind", "text", "createdAt"]))
            }
        }
    }

    func testUpdateImmediatelyChangesTextFilterResults() throws {
        try withStore { store in
            let link = try store.addLink("https://example.com/old")
            let note = try store.addNote("old note")
            let updatedLink = try store.update(id: link.id, text: "https://example.com/updated")
            let updatedNote = try store.update(id: note.id, text: "updated note")
            let records = try store.load()
            XCTAssertEqual(LocalInboxTextFilter.filter(items: records, query: "old", text: { $0.text }), [])
            XCTAssertEqual(LocalInboxTextFilter.filter(items: records, query: "UPDATED", text: { $0.text }).map(\.id),
                           records.map(\.id))
            XCTAssertEqual(LocalInboxTextFilter.filter(items: records, query: "/updated", text: { $0.text }), [updatedLink])
            XCTAssertEqual(LocalInboxTextFilter.filter(items: records, query: "updated note", text: { $0.text }), [updatedNote])
        }
    }

    func testInvalidLinkUpdateLeavesFileByteIdentical() throws {
        try withStore { store in
            let link = try store.addLink("https://example.com")
            let note = try store.addNote("keep")
            let file = store.directory.appendingPathComponent("items.json")
            let originalData = try Data(contentsOf: file)
            let originalRecords = try store.load()
            for invalid in ["", "example.com", "https://", "https://exa mple.com", "https://example.com/a b",
                            "https://example.com/a\nb", "file:///tmp/test", "javascript:alert(1)"] {
                XCTAssertThrowsError(try store.update(id: link.id, text: invalid)) { error in
                    guard case LocalInboxStoreError.invalidLink = error else {
                        return XCTFail("Expected invalidLink, got \(error)")
                    }
                }
                XCTAssertEqual(try Data(contentsOf: file), originalData)
                XCTAssertEqual(try LocalInboxStore(directory: store.directory).load(), originalRecords)
            }
            XCTAssertEqual(Set(try store.load().map(\.id)), Set([link.id, note.id]))
        }
    }

    func testEmptyNoteUpdateLeavesFileByteIdentical() throws {
        try withStore { store in
            let note = try store.addNote("keep")
            let file = store.directory.appendingPathComponent("items.json")
            let originalData = try Data(contentsOf: file)
            for empty in ["", " \n\t"] {
                XCTAssertThrowsError(try store.update(id: note.id, text: empty)) { error in
                    guard case LocalInboxStoreError.emptyNote = error else {
                        return XCTFail("Expected emptyNote, got \(error)")
                    }
                }
                XCTAssertEqual(try Data(contentsOf: file), originalData)
                XCTAssertEqual(try store.load(), [note])
            }
        }
    }

    func testMissingUpdateDoesNotCreateRecordsOrFiles() throws {
        try withStore { store in
            XCTAssertThrowsError(try store.update(id: UUID(), text: "not an addition")) { error in
                guard case LocalInboxStoreError.notFound = error else {
                    return XCTFail("Expected notFound, got \(error)")
                }
            }
            XCTAssertFalse(FileManager.default.fileExists(atPath: store.directory.path))
            let note = try store.addNote("keep")
            let file = store.directory.appendingPathComponent("items.json")
            let originalData = try Data(contentsOf: file)
            XCTAssertThrowsError(try store.update(id: UUID(), text: "not an addition")) { error in
                guard case LocalInboxStoreError.notFound = error else {
                    return XCTFail("Expected notFound, got \(error)")
                }
            }
            XCTAssertEqual(try Data(contentsOf: file), originalData)
            XCTAssertEqual(try store.load(), [note])
        }
    }

    func testLoadingRecordAndChangingDraftDoesNotWrite() throws {
        try withStore { store in
            let note = try store.addNote("saved note")
            let file = store.directory.appendingPathComponent("items.json")
            let originalData = try Data(contentsOf: file)
            var draft = try XCTUnwrap(store.load().first).text
            draft = "unsaved edits"
            XCTAssertNotEqual(draft, note.text)
            XCTAssertEqual(try LocalInboxStore(directory: store.directory).load(), [note])
            XCTAssertEqual(try Data(contentsOf: file), originalData)
            let updated = try store.update(id: note.id, text: draft)
            XCTAssertEqual(try store.load(), [updated])
            XCTAssertNotEqual(try Data(contentsOf: file), originalData)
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
            XCTAssertThrowsError(try store.update(id: UUID(), text: "new"))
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
