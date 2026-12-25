import AppKit
import GomCore

@MainActor
final class SearchPanel: NSObject {
    private let store: ClipboardStore
    private let panel = KeyPanel(
        contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
        styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered,
        defer: true)
    private let searchField = NSSearchField()
    private let entryList: EntryList
    private let messageLabel = NSTextField(labelWithString: "")
    private var searching: Task<Void, Never>?

    init(store: ClipboardStore) {
        self.store = store
        entryList = EntryList(store: store)
        super.init()
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.delegate = self
        searchField.delegate = self
        entryList.onClick = { [unowned self] in copy($0) }
        layOut()
    }

    func show() {
        searchField.stringValue = ""
        search()
        if let screen = NSScreen.main {
            let area = screen.visibleFrame
            panel.setFrameOrigin(
                NSPoint(x: area.midX - panel.frame.width / 2, y: area.midY - panel.frame.height / 2))
        }
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(searchField)
    }

    private func close() {
        guard panel.isVisible else { return }
        searching?.cancel()
        entryList.show([])
        panel.orderOut(nil)
    }

    private func search() {
        let text = searchField.stringValue
        searching?.cancel()
        searching = Task {
            do {
                let entries = try await store.entries(matching: text)
                guard !Task.isCancelled else { return }
                let isSearchEmpty = text.allSatisfy(\.isWhitespace)
                show(message: isSearchEmpty ? "Nothing copied yet" : "No matches", isShown: entries.isEmpty)
                entryList.show(entries)
            } catch {
                fail(error)
            }
        }
    }

    private func copySelected() {
        Task {
            // Return can be pressed before the results of the last typed letter are here.
            await searching?.value
            if let entry = entryList.selectedEntry {
                copy(entry)
            }
        }
    }

    private func copy(_ entry: ClipboardEntry) {
        Task {
            do {
                let content = try await store.content(of: entry.id)
                guard panel.isVisible, let content else { return }
                content.write(to: .general)
                close()
            } catch {
                fail(error)
            }
        }
    }

    private func fail(_ error: any Error) {
        guard !Task.isCancelled else { return }
        let failure = error as NSError
        logger.error("Search failed: \(failure.domain, privacy: .public) \(failure.code, privacy: .public)")
        entryList.show([])
        show(message: "The clipboard history could not be read", isShown: true)
    }

    private func show(message: String, isShown: Bool) {
        messageLabel.stringValue = message
        messageLabel.isHidden = !isShown
    }

    private func layOut() {
        searchField.placeholderString = "Search"
        searchField.controlSize = .large
        searchField.setAccessibilityLabel("Search clipboard")
        messageLabel.textColor = .secondaryLabelColor
        messageLabel.isHidden = true
        let footer = NSTextField(labelWithString: "↑↓ to move, Return to copy, Esc to close")
        footer.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        footer.textColor = .secondaryLabelColor

        let content = NSView()
        for view in [searchField, entryList, messageLabel, footer] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }
        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            searchField.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 12),
            searchField.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -12),
            entryList.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 8),
            entryList.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            entryList.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            footer.topAnchor.constraint(equalTo: entryList.bottomAnchor, constant: 8),
            footer.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            footer.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -10),
            messageLabel.centerXAnchor.constraint(equalTo: entryList.centerXAnchor),
            messageLabel.centerYAnchor.constraint(equalTo: entryList.centerYAnchor),
        ])
        let background = NSBox()
        background.boxType = .custom
        background.cornerRadius = 12
        background.fillColor = .windowBackgroundColor
        background.borderColor = .separatorColor
        background.contentViewMargins = .zero
        background.contentView = content
        panel.contentView = background
    }
}

extension SearchPanel: NSWindowDelegate, NSSearchFieldDelegate {
    func windowDidResignKey(_ notification: Notification) {
        close()
    }

    func controlTextDidChange(_ notification: Notification) {
        search()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.moveDown):
            entryList.moveSelection(by: 1)
        case #selector(NSResponder.moveUp):
            entryList.moveSelection(by: -1)
        case #selector(NSResponder.insertNewline):
            copySelected()
        case #selector(NSResponder.cancelOperation):
            close()
        default:
            return false
        }
        return true
    }
}

private final class KeyPanel: NSPanel {
    // A panel without a title bar cannot get the keyboard by default.
    override var canBecomeKey: Bool { true }
}
