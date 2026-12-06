import AppKit
import ImageIO
import SwiftUI
import OctoshotCore

@MainActor
final class ScreenshotHistoryWindowController {
    static let shared = ScreenshotHistoryWindowController()
    private var window: NSWindow?

    func show() {
        let view = ScreenshotHistoryView()
        let hosting = NSHostingController(rootView: view)
        if window == nil {
            let window = NSWindow(contentViewController: hosting)
            window.title = OctoshotL10n.historyWindowTitle
            window.setContentSize(NSSize(width: 880, height: 560))
            window.minSize = NSSize(width: 640, height: 400)
            window.center()
            self.window = window
        } else {
            window?.contentViewController = hosting
            window?.title = OctoshotL10n.historyWindowTitle
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

private enum HistoryItem: Identifiable {
    case screenshot(ScreenshotHistoryEntry)
    case inbox(LocalInboxRecord)

    var id: String {
        switch self {
        case .screenshot(let entry): return "screenshot:\(entry.url.absoluteString)"
        case .inbox(let record): return "inbox:\(record.id.uuidString)"
        }
    }

    var date: Date {
        switch self {
        case .screenshot(let entry): return entry.modifiedAt
        case .inbox(let record): return record.createdAt
        }
    }

    var title: String {
        switch self {
        case .screenshot(let entry): return entry.filename
        case .inbox(let record): return record.text
        }
    }
}

struct ScreenshotHistoryView: View {
    @State private var entries: [HistoryItem] = []
    @State private var filterQuery = ""
    @State private var selection: String?
    @State private var previewImage: NSImage?
    @State private var loadToken = UUID()
    @State private var editorTarget: InboxEditorTarget?

    private let inboxStore = LocalInboxStore()

    private let thumbSize: CGFloat = 96
    private let columns = [GridItem(.adaptive(minimum: 108), spacing: 8)]

    private var filteredEntries: [HistoryItem] {
        LocalInboxTextFilter.filter(items: entries, query: filterQuery, text: { $0.title })
    }

    var body: some View {
        NavigationSplitView {
            Group {
                if entries.isEmpty {
                    ContentUnavailableView(
                        OctoshotL10n.historyEmptyLibrary,
                        systemImage: "photo.on.rectangle.angled"
                    )
                } else if filteredEntries.isEmpty {
                    ContentUnavailableView(
                        OctoshotL10n.inboxNoFilterMatches,
                        systemImage: "line.3.horizontal.decrease.circle"
                    )
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 8) {
                            ForEach(filteredEntries) { entry in
                                itemCell(entry)
                            }
                        }
                        .padding(8)
                    }
                }
            }
            .safeAreaInset(edge: .top) {
                HStack {
                    TextField(OctoshotL10n.inboxFilterPrompt, text: $filterQuery)
                        .textFieldStyle(.roundedBorder)
                    if !filterQuery.isEmpty {
                        Button(OctoshotL10n.inboxClearFilter, systemImage: "xmark.circle.fill") {
                            filterQuery = ""
                        }
                        .labelStyle(.iconOnly)
                    }
                }
                .padding(8)
            }
            .navigationTitle(OctoshotL10n.historyWindowTitle)
            .toolbar {
                ToolbarItemGroup {
                    Button(OctoshotL10n.inboxAddLink) { editorTarget = .add(.link) }
                    Button(OctoshotL10n.inboxAddNote) { editorTarget = .add(.note) }
                    Button(OctoshotL10n.historyRefresh) { reload() }
                    Button(OctoshotL10n.historyOpenFolder) {
                        NSWorkspace.shared.open(AppSettings.shared.saveDirectory)
                    }
                }
            }
        } detail: {
            detailPane
        }
        .onAppear { reload() }
        .onReceive(NotificationCenter.default.publisher(for: .octoshotRecentCapturesDidChange)) { _ in
            reload()
        }
        .onChange(of: selection) { _, newValue in
            loadPreview(for: newValue)
        }
        .onChange(of: filterQuery) { _, _ in
            selectVisibleEntry()
        }
        .sheet(isPresented: Binding(
            get: { editorTarget != nil },
            set: { if !$0 { editorTarget = nil } }
        )) {
            if let target = editorTarget {
                InboxItemEditor(target: target, store: inboxStore) { record in
                    editorTarget = nil
                    reload()
                    let recordID = HistoryItem.inbox(record).id
                    if filteredEntries.contains(where: { $0.id == recordID }) {
                        selection = recordID
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func itemCell(_ entry: HistoryItem) -> some View {
        let isSelected = selection == entry.id
        VStack(spacing: 4) {
            Group {
                switch entry {
                case .screenshot(let screenshot):
                    HistoryThumbnailView(url: screenshot.url, size: thumbSize)
                case .inbox(let record):
                    VStack(spacing: 6) {
                        Image(systemName: record.kind == .link ? "link" : "note.text")
                            .font(.title2)
                        Text(record.kind == .link ? OctoshotL10n.inboxLink : OctoshotL10n.inboxNote)
                            .font(.caption)
                        Text(record.text)
                            .font(.caption)
                            .lineLimit(2)
                    }
                    .padding(4)
                }
            }
            .frame(width: thumbSize, height: thumbSize)
            .background(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: isSelected ? 2 : 1)
            )
            Text(entry.date, style: .date)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .help(entry.title)
        .onTapGesture {
            selection = entry.id
        }
        .contextMenu {
            switch entry {
            case .screenshot(let screenshot): historyActions(for: screenshot.url)
            case .inbox(let record): inboxActions(for: record)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { selection = entry.id }
    }

    @ViewBuilder
    private var detailPane: some View {
        if let entry = filteredEntries.first(where: { $0.id == selection }) {
            switch entry {
            case .screenshot(let screenshot):
                screenshotDetail(url: screenshot.url)
            case .inbox(let record):
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(record.kind == .link ? OctoshotL10n.inboxLink : OctoshotL10n.inboxNote)
                            .font(.headline)
                        Spacer()
                        inboxActions(for: record)
                    }
                    Text(record.createdAt, style: .date)
                        .foregroundStyle(.secondary)
                    ScrollView {
                        Text(record.text)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding()
            }
        } else {
            ContentUnavailableView(
                OctoshotL10n.historyEmptySelection,
                systemImage: "photo"
            )
        }
    }

    @ViewBuilder
    private func screenshotDetail(url: URL) -> some View {
        if let image = previewImage {
            VStack(spacing: 0) {
                HStack {
                    Text(url.lastPathComponent)
                        .font(.headline)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    actionButtons(for: url, image: image)
                }
                .padding()

                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
            }
        } else {
            VStack(spacing: 12) {
                Text(url.lastPathComponent)
                Button(OctoshotL10n.historyRevealInFinder) { ScreenshotHistoryStore.revealInFinder(url: url) }
                Button(OctoshotL10n.historyDelete, role: .destructive) { confirmDelete(url: url) }
            }
        }
    }

    @ViewBuilder
    private func inboxActions(for record: LocalInboxRecord) -> some View {
        Button(record.kind == .link ? OctoshotL10n.inboxEditLink : OctoshotL10n.inboxEditNote) {
            editorTarget = .edit(record)
        }
        if record.kind == .note {
            Button(OctoshotL10n.ocrCopy) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(record.text, forType: .string)
            }
        }
        if let url = record.url {
            Button(OctoshotL10n.ocrCopy) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(url.absoluteString, forType: .string)
            }
            Button(OctoshotL10n.inboxOpenLink) { NSWorkspace.shared.open(url) }
        }
        Button(OctoshotL10n.historyDelete, role: .destructive) {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = OctoshotL10n.inboxDeleteTitle
            alert.informativeText = OctoshotL10n.inboxDeleteMessage
            alert.addButton(withTitle: OctoshotL10n.historyDelete)
            alert.addButton(withTitle: OctoshotL10n.historyCancel)
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            do {
                try inboxStore.delete(id: record.id)
                reload()
            } catch {
                showInboxError(error)
            }
        }
    }

    @ViewBuilder
    private func actionButtons(for url: URL, image: NSImage) -> some View {
        HStack {
            Button(OctoshotL10n.ocrCopy) { ScreenshotHistoryStore.copyToClipboard(url: url) }
            Button(OctoshotL10n.historyPinAction) { PinnedScreenshotManager.shared.pin(image: image) }
            Button(OctoshotL10n.ocrAction) { FeatureCoordinator.shared.showOCR(with: image) }
            Button(OctoshotL10n.historyRevealInFinder) { ScreenshotHistoryStore.revealInFinder(url: url) }
            Button(OctoshotL10n.historyDelete, role: .destructive) { confirmDelete(url: url) }
        }
    }

    @ViewBuilder
    private func historyActions(for url: URL) -> some View {
        Button(OctoshotL10n.ocrCopy) { ScreenshotHistoryStore.copyToClipboard(url: url) }
        if let image = NSImage(contentsOf: url) {
            Button(OctoshotL10n.historyPinAction) { PinnedScreenshotManager.shared.pin(image: image) }
            Button(OctoshotL10n.ocrAction) { FeatureCoordinator.shared.showOCR(with: image) }
        }
        Button(OctoshotL10n.historyRevealInFinder) { ScreenshotHistoryStore.revealInFinder(url: url) }
        Divider()
        Button(OctoshotL10n.historyDelete, role: .destructive) { confirmDelete(url: url) }
    }

    private func reload() {
        var items = ScreenshotHistoryStore.loadEntries().map(HistoryItem.screenshot)
        do {
            items += try inboxStore.load().map(HistoryItem.inbox)
        } catch {
            showInboxError(error)
        }
        entries = items.sorted {
            if $0.date != $1.date { return $0.date > $1.date }
            return $0.id < $1.id
        }
        selectVisibleEntry()
        loadPreview(for: selection)
    }

    private func selectVisibleEntry() {
        let visibleEntries = filteredEntries
        if let selection, !visibleEntries.contains(where: { $0.id == selection }) {
            self.selection = visibleEntries.first?.id
        } else if selection == nil {
            selection = visibleEntries.first?.id
        }
    }

    private func showInboxError(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = OctoshotL10n.inboxError
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }

    private func loadPreview(for id: String?) {
        let token = UUID()
        loadToken = token
        previewImage = nil
        guard case .screenshot(let screenshot) = entries.first(where: { $0.id == id }) else { return }
        let url = screenshot.url
        Task.detached(priority: .userInitiated) {
            let image = NSImage(contentsOf: url)
            await MainActor.run {
                guard loadToken == token, selection == id else { return }
                previewImage = image
            }
        }
    }

    private func confirmDelete(url: URL) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = OctoshotL10n.historyDeleteConfirmTitle
        alert.informativeText = OctoshotL10n.historyDeleteConfirmMessage(url.lastPathComponent)
        alert.addButton(withTitle: OctoshotL10n.historyDelete)
        alert.addButton(withTitle: OctoshotL10n.historyCancel)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try ScreenshotHistoryStore.delete(url: url)
            reload()
        } catch {
            let err = NSAlert()
            err.messageText = OctoshotL10n.historyDeleteFailed
            err.informativeText = error.localizedDescription
            err.runModal()
        }
    }
}

private enum InboxEditorTarget {
    case add(LocalInboxRecord.Kind)
    case edit(LocalInboxRecord)

    var kind: LocalInboxRecord.Kind {
        switch self {
        case .add(let kind): return kind
        case .edit(let record): return record.kind
        }
    }

    var title: String {
        switch self {
        case .add(.link): return OctoshotL10n.inboxAddLink
        case .add(.note): return OctoshotL10n.inboxAddNote
        case .edit(let record):
            return record.kind == .link ? OctoshotL10n.inboxEditLink : OctoshotL10n.inboxEditNote
        }
    }
}

private struct InboxItemEditor: View {
    let target: InboxEditorTarget
    let store: LocalInboxStore
    let onSave: (LocalInboxRecord) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var errorMessage: String?

    init(target: InboxEditorTarget, store: LocalInboxStore, onSave: @escaping (LocalInboxRecord) -> Void) {
        self.target = target
        self.store = store
        self.onSave = onSave
        if case .edit(let record) = target {
            _text = State(initialValue: record.text)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(target.title)
                .font(.headline)
            if target.kind == .link {
                TextField(OctoshotL10n.inboxLinkPrompt, text: $text)
                    .textFieldStyle(.roundedBorder)
            } else {
                TextEditor(text: $text)
                    .frame(minHeight: 160)
                    .accessibilityLabel(OctoshotL10n.inboxNote)
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button(OctoshotL10n.historyCancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(OctoshotL10n.inboxSave) { save() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private func save() {
        do {
            let record: LocalInboxRecord
            switch target {
            case .add(.link): record = try store.addLink(text)
            case .add(.note): record = try store.addNote(text)
            case .edit(let original): record = try store.update(id: original.id, text: text)
            }
            onSave(record)
        } catch LocalInboxStoreError.invalidLink {
            errorMessage = OctoshotL10n.inboxInvalidLink
        } catch LocalInboxStoreError.emptyNote {
            errorMessage = OctoshotL10n.inboxEmptyNote
        } catch LocalInboxStoreError.notFound {
            errorMessage = OctoshotL10n.inboxItemNotFound
        } catch {
            errorMessage = "\(OctoshotL10n.inboxError)\n\(error.localizedDescription)"
        }
    }
}

private struct HistoryThumbnailView: View {
    let url: URL
    let size: CGFloat
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .clipped()
        .task(id: url) {
            image = await loadThumbnail()
        }
    }

    private func loadThumbnail() async -> NSImage? {
        await Task.detached(priority: .utility) {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
                return NSImage(contentsOf: url)
            }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: size * 2,
                kCGImageSourceCreateThumbnailWithTransform: true,
            ]
            guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
                return NSImage(contentsOf: url)
            }
            return NSImage(cgImage: cgImage, size: NSSize(width: size, height: size))
        }.value
    }
}
