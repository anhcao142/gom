import CryptoKit
import Foundation

public actor ClipboardStore {
    private static let layout = """
        CREATE TABLE IF NOT EXISTS entry(
            id INTEGER PRIMARY KEY,
            digest BLOB NOT NULL UNIQUE,
            copied REAL NOT NULL,
            kind TEXT NOT NULL,
            width INTEGER,
            height INTEGER,
            text TEXT,
            image BLOB
        );
        CREATE INDEX IF NOT EXISTS entry_copied ON entry(copied);
        CREATE VIRTUAL TABLE IF NOT EXISTS search USING fts5(text, tokenize = 'trigram');
        INSERT INTO search(search, rank) VALUES('secure-delete', 1);
        """
    private static let countLimit = 200
    private static let previewLength = 300
    private static let blankCharacters = """
        char(9, 10, 11, 12, 13, 32, 133, 160, 5760, 8192, 8193, 8194, 8195, 8196, 8197, 8198, 8199, 8200, 8201, 8202, \
        8232, 8233, 8239, 8287, 12288)
        """
    private static let lifetime: TimeInterval = 30 * 24 * 60 * 60

    private let file: URL
    private var openedDatabase: Database?

    public init(file: URL) {
        self.file = file
    }

    @discardableResult
    public func add(_ content: ClipboardContent, at date: Date) throws -> Bool {
        switch content {
        case .text(let text):
            let kind = ClipboardEntry.isLink(text) ? "link" : "text"
            try add(Data(text.utf8), kind: kind, text: text, image: nil, at: date)
        case .image(let copiedImage):
            guard let image = PNGImage(copiedImage), image.data.count <= ClipboardContent.byteLimit else {
                return false
            }
            try add(image.data, kind: "image", text: nil, image: image, at: date)
        }
        return true
    }

    public func entries(matching text: String) throws -> [ClipboardEntry] {
        try Task.checkCancellation()
        let query = SearchQuery(text)
        var conditions = query.likePatterns.map { _ in "search.text LIKE ? ESCAPE '\\'" }
        var values = query.likePatterns.map(DatabaseValue.text)
        if let matchExpression = query.matchExpression {
            conditions.append("search MATCH ?")
            values.append(.text(matchExpression))
        }
        var filter = ""
        if !conditions.isEmpty {
            filter = "JOIN search ON search.rowid = entry.id WHERE \(conditions.joined(separator: " AND "))"
        }
        return try database().rows(
            """
            SELECT id, kind, width, height, copied,
                substr(ltrim(entry.text, \(Self.blankCharacters)), 1, \(Self.previewLength)) FROM entry
            \(filter) ORDER BY copied DESC, id DESC LIMIT \(Self.countLimit)
            """,
            values, read: Self.entry)
    }

    public func content(of id: Int64) throws -> ClipboardContent? {
        try Task.checkCancellation()
        let contents = try database().rows("SELECT text, image FROM entry WHERE id = ?", [.integer(id)]) { row in
            row.text(0).map(ClipboardContent.text) ?? row.blob(1).map(ClipboardContent.image)
        }
        return contents.first ?? nil
    }

    public func deleteExpired(at now: Date) throws {
        let database = try database()
        let oldestKept = DatabaseValue.real((now - Self.lifetime).timeIntervalSinceReferenceDate)
        var deletedIDs: [Int64] = []
        try database.transaction {
            try database.run(
                "DELETE FROM search WHERE rowid IN (SELECT id FROM entry WHERE copied < ?)", [oldestKept])
            deletedIDs = try database.rows("DELETE FROM entry WHERE copied < ? RETURNING id", [oldestKept]) {
                $0.integer(0)
            }
        }
        if !deletedIDs.isEmpty {
            // SQLite does not erase the copies it leaves behind when it moves rows between pages.
            try database.execute("VACUUM")
        }
        // The write-ahead log can still hold the deleted text until it is emptied.
        try database.execute("PRAGMA wal_checkpoint(TRUNCATE)")
    }

    func database() throws -> Database {
        if let openedDatabase { return openedDatabase }
        let database = try Database(file: file)
        try database.transaction { try database.execute(Self.layout) }
        openedDatabase = database
        return database
    }

    private func add(_ bytes: Data, kind: String, text: String?, image: PNGImage?, at date: Date) throws {
        let database = try database()
        let digest = DatabaseValue.blob(Data(SHA256.hash(data: bytes)))
        let copied = DatabaseValue.real(date.timeIntervalSinceReferenceDate)
        try database.transaction {
            let ids = try database.rows("SELECT id FROM entry WHERE digest = ?", [digest]) { $0.integer(0) }
            if let id = ids.first {
                try database.run("UPDATE entry SET copied = ? WHERE id = ?", [copied, .integer(id)])
                return
            }
            try database.run(
                "INSERT INTO entry(digest, copied, kind, width, height, text, image) VALUES(?, ?, ?, ?, ?, ?, ?)",
                [
                    digest, copied, .text(kind),
                    image.map { .integer(Int64($0.width)) } ?? .null,
                    image.map { .integer(Int64($0.height)) } ?? .null,
                    text.map(DatabaseValue.text) ?? .null,
                    image.map { .blob($0.data) } ?? .null,
                ])
            if let text {
                try database.run(
                    "INSERT INTO search(rowid, text) VALUES(last_insert_rowid(), ?)", [.text(text.foldedForSearch)])
            }
        }
    }

    private static func entry(from row: DatabaseRow) -> ClipboardEntry {
        let kind: ClipboardEntry.Kind
        switch row.text(1) {
        case "image": kind = .image(width: Int(row.integer(2)), height: Int(row.integer(3)))
        case "link": kind = .link
        default: kind = .text
        }
        return ClipboardEntry(
            id: row.integer(0), kind: kind, copyDate: Date(timeIntervalSinceReferenceDate: row.real(4)),
            beginning: row.text(5) ?? "")
    }
}
