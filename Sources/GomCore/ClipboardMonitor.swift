import AppKit

@MainActor
public final class ClipboardMonitor {
    public var isPaused = false {
        didSet { seenChangeCount = pasteboard.changeCount }
    }
    private let pasteboard: NSPasteboard
    private let onCopy: (ClipboardContent) -> Void
    private var seenChangeCount: Int

    public init(pasteboard: NSPasteboard, onCopy: @escaping (ClipboardContent) -> Void) {
        self.pasteboard = pasteboard
        self.onCopy = onCopy
        seenChangeCount = pasteboard.changeCount
    }

    public var isBlocked: Bool {
        pasteboard.accessBehavior == .ask || pasteboard.accessBehavior == .alwaysDeny
    }

    public func check() {
        let changeCount = pasteboard.changeCount
        guard !isPaused, changeCount != seenChangeCount else { return }
        // An app first clears the pasteboard and then fills it, and only the clearing raises the count.
        guard let types = pasteboard.types, !types.isEmpty else { return }
        seenChangeCount = changeCount
        guard !isBlocked, let content = ClipboardContent(from: pasteboard) else { return }
        // The read waits while macOS asks the user, and the content can then come from a later copy.
        guard pasteboard.changeCount == changeCount else { return }
        onCopy(content)
    }
}
