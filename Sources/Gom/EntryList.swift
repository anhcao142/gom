import AppKit
import GomCore

final class EntryList: NSScrollView, NSTableViewDataSource, NSTableViewDelegate {
    var onClick: (ClipboardEntry) -> Void = { _ in }
    private let store: ClipboardStore
    private let tableView = NSTableView()
    private var entries: [ClipboardEntry] = []

    init(store: ClipboardStore) {
        self.store = store
        super.init(frame: .zero)
        let column = NSTableColumn()
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.style = .inset
        tableView.rowHeight = EntryCell.height
        tableView.backgroundColor = .clear
        tableView.allowsEmptySelection = false
        tableView.refusesFirstResponder = true
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(rowClicked)
        tableView.setAccessibilityLabel("Clipboard history")
        documentView = tableView
        drawsBackground = false
        hasVerticalScroller = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    var selectedEntry: ClipboardEntry? {
        entries.indices.contains(tableView.selectedRow) ? entries[tableView.selectedRow] : nil
    }

    func show(_ newEntries: [ClipboardEntry]) {
        entries = newEntries
        tableView.reloadData()
        select(0)
    }

    func moveSelection(by offset: Int) {
        select(tableView.selectedRow + offset)
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        entries.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let reusedCell = tableView.makeView(withIdentifier: EntryCell.identifier, owner: nil)
        let cell = reusedCell as? EntryCell ?? EntryCell()
        cell.show(entries[row], from: store)
        return cell
    }

    func tableView(_ tableView: NSTableView, didRemove rowView: NSTableRowView, forRow row: Int) {
        (rowView.view(atColumn: 0) as? EntryCell)?.cancelThumbnail()
    }

    @objc private func rowClicked() {
        guard entries.indices.contains(tableView.clickedRow) else { return }
        onClick(entries[tableView.clickedRow])
    }

    private func select(_ row: Int) {
        guard entries.indices.contains(row) else { return }
        tableView.selectRowIndexes([row], byExtendingSelection: false)
        tableView.scrollRowToVisible(row)
    }
}

private final class EntryCell: NSTableCellView {
    static let identifier = NSUserInterfaceItemIdentifier("entry")
    static let height: CGFloat = 34
    private static let thumbnailSize = NSSize(width: 40, height: 26)

    private let iconView = NSImageView()
    private let thumbnailView = NSImageView()
    private let previewLabel = NSTextField(labelWithString: "")
    private let timeLabel = NSTextField(labelWithString: "")
    private var loading: Task<Void, Never>?

    init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        iconView.contentTintColor = .secondaryLabelColor
        previewLabel.lineBreakMode = .byTruncatingTail
        previewLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        previewLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        timeLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        timeLabel.textColor = .secondaryLabelColor
        timeLabel.setContentHuggingPriority(.required, for: .horizontal)

        let content = NSStackView(views: [iconView, thumbnailView, previewLabel, timeLabel])
        content.distribution = .fill
        content.spacing = 8
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 18),
            thumbnailView.widthAnchor.constraint(equalToConstant: Self.thumbnailSize.width),
            thumbnailView.heightAnchor.constraint(equalToConstant: Self.thumbnailSize.height),
            content.leadingAnchor.constraint(equalTo: leadingAnchor),
            content.trailingAnchor.constraint(equalTo: trailingAnchor),
            content.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    func show(_ entry: ClipboardEntry, from store: ClipboardStore) {
        let age = Date.RelativeFormatStyle(
            presentation: .named, unitsStyle: .abbreviated, locale: Locale(identifier: "en"))
        previewLabel.stringValue = entry.preview
        timeLabel.stringValue = entry.copyDate.formatted(age)
        thumbnailView.image = nil
        thumbnailView.isHidden = true
        switch entry.kind {
        case .text:
            showIcon("text.alignleft", description: "Text")
        case .link:
            showIcon("link", description: "Link")
        case .image:
            showIcon("photo", description: "Image")
            loadThumbnail(of: entry, from: store)
        }
    }

    func cancelThumbnail() {
        loading?.cancel()
    }

    private func showIcon(_ name: String, description: String) {
        iconView.image = NSImage(systemSymbolName: name, accessibilityDescription: description)
    }

    private func loadThumbnail(of entry: ClipboardEntry, from store: ClipboardStore) {
        thumbnailView.isHidden = false
        loading = Task {
            // A damaged history also stops the search itself, and the panel says so then.
            guard case .image(let image) = try? await store.content(of: entry.id) else { return }
            let thumbnail = await Self.thumbnail(of: image)
            guard let thumbnail, !Task.isCancelled else { return }
            thumbnailView.image = NSImage(cgImage: thumbnail, size: .zero)
        }
    }

    @concurrent
    private nonisolated static func thumbnail(of image: Data) async -> CGImage? {
        guard let source = CGImageSourceCreateWithData(image as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 80,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
