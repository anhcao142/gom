import Foundation
import Testing

@testable import GomCore

struct ClipboardStoreTests {
    private func permissions(of url: URL) throws -> Int? {
        try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))[.posixPermissions] as? Int
    }

    private func expectIndexInStep(_ store: ClipboardStore, sourceLocation: SourceLocation = #_sourceLocation)
        async throws
    {
        let entryIDs = try await store.integers("SELECT id FROM entry WHERE text IS NOT NULL ORDER BY id")
        let indexedIDs = try await store.integers("SELECT rowid FROM search ORDER BY rowid")
        #expect(entryIDs == indexedIDs, sourceLocation: sourceLocation)
        try await store.execute("INSERT INTO search(search, rank) VALUES('integrity-check', 1)")
    }

    @Test func sameContentMovesToTheTop() async throws {
        try await withStoreFixture { fixture in
            let image = try sampleImage(width: 4, height: 3, type: .png)
            try await fixture.add("first", "second")
            try await fixture.store.add(.image(image), at: sampleDate(second: 10))
            #expect(try await fixture.previews() == ["Image, 4 × 3", "second", "first"])

            try await fixture.store.add(.text("first"), at: sampleDate(second: 20))
            #expect(try await fixture.previews() == ["first", "Image, 4 × 3", "second"])
            try await fixture.store.add(.image(image), at: sampleDate(second: 30))
            #expect(try await fixture.previews() == ["Image, 4 × 3", "first", "second"])
            try await fixture.expect("first", finds: ["first"])
            try await expectIndexInStep(fixture.store)
        }
    }

    @Test func textThatDiffersInCaseMarksOrSpaceIsAnotherEntry() async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("hop", "Hop", "họp", "hop ")
            #expect(try await fixture.previews().count == 4)
        }
    }

    @Test func deletesEntriesLastCopiedMoreThan30DaysAgo() async throws {
        try await withStoreFixture { fixture in
            let store = fixture.store
            try await store.add(.text("old and gone"), at: sampleDate(day: 0))
            try await store.add(.text("old but copied again"), at: sampleDate(day: 0))
            try await store.add(.text("exactly 30 days"), at: sampleDate(day: 1))
            try await store.add(.image(try sampleImage(width: 2, height: 2, type: .png)), at: sampleDate(day: 0))
            try await store.add(.text("old but copied again"), at: sampleDate(day: 5))

            try await store.deleteExpired(at: sampleDate(day: 31))

            #expect(try await fixture.previews() == ["old but copied again", "exactly 30 days"])
            try await fixture.expect("gone", finds: [])
            try await fixture.expect("old", finds: ["old but copied again"])
            try await expectIndexInStep(store)
        }
    }

    @Test func expiredTextIsGoneFromTheFiles() async throws {
        try await withStoreFixture { fixture in
            let secret = "zebra-crossing-7391"
            for number in 1...50 {
                try await fixture.store.add(.text("kept \(number)"), at: sampleDate(day: 20))
            }
            try await fixture.store.add(.text(secret), at: sampleDate(day: 0))
            #expect(try fixture.storedBytes().contains(Data(secret.utf8)))

            try await fixture.store.deleteExpired(at: sampleDate(day: 31))

            let bytes = try fixture.storedBytes()
            #expect(!bytes.contains(Data(secret.utf8)))
            #expect(!bytes.contains(Data("zeb".utf8)))
            #expect(!bytes.contains(Data("391".utf8)))
        }
    }

    @Test func expiredTextIsGoneFromALargeHistory() async throws {
        try await withStoreFixture { fixture in
            let store = fixture.store
            for number in 1...500 {
                let words = String(repeating: "word\(number) ", count: number % 60)
                try await store.add(.text("expired-\(number)-row \(words)"), at: sampleDate(day: 0))
                try await store.add(.text("kept-\(number)-row \(words)"), at: sampleDate(day: 20))
            }
            let keptIDs = try await store.integers("SELECT id FROM entry WHERE text LIKE 'kept-%' ORDER BY id")

            try await store.deleteExpired(at: sampleDate(day: 31))

            #expect(try !fixture.storedBytes().contains(Data("expired-".utf8)))
            #expect(try await store.integers("SELECT id FROM entry ORDER BY id") == keptIDs)
            try await expectIndexInStep(store)
            let previews = try await fixture.previews(for: "kept-300-row")
            #expect(previews == ["kept-300-row"])
            for name in ["clipboard.sqlite", "clipboard.sqlite-wal", "clipboard.sqlite-shm"] {
                #expect(try permissions(of: fixture.folder.appending(path: name)) == 0o600)
            }
        }
    }

    @Test func failedAddLeavesNoHalfEntry() async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("first")
            try await fixture.store.execute("INSERT INTO search(rowid, text) VALUES(2, 'in the way')")
            await #expect(throws: DatabaseError.self) {
                try await fixture.store.add(.text("second"), at: sampleDate(second: 5))
            }
            #expect(try await fixture.previews() == ["first"])
        }
    }

    @Test func historyIsKeptWhenTheAppStartsAgain() async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("first")
            let reopened = ClipboardStore(file: fixture.file)
            #expect(try await reopened.entries(matching: "first").map(\.preview) == ["first"])
            try await expectIndexInStep(reopened)
        }
    }

    @Test func indexMadeWithTheOldTokenizerStillWorks() async throws {
        try await withStoreFixture { fixture in
            let old = try Database(file: fixture.file)
            try old.execute(
                "CREATE VIRTUAL TABLE search USING fts5(text, tokenize = 'trigram remove_diacritics 1')")
            try await fixture.add("Họp nhóm", "Đường đi")
            try await fixture.expect("hop", finds: ["Họp nhóm"])
            try await fixture.expect("đường", finds: ["Đường đi"])
            try await expectIndexInStep(fixture.store)
        }
    }

    @Test func filesArePrivate() async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("first")
            #expect(try permissions(of: fixture.folder) == 0o700)
            for name in ["clipboard.sqlite", "clipboard.sqlite-wal", "clipboard.sqlite-shm"] {
                #expect(try permissions(of: fixture.folder.appending(path: name)) == 0o600)
            }
        }
    }

    @Test func imagesAreStoredAsPNG() async throws {
        try await withStoreFixture { fixture in
            try await fixture.store.add(
                .image(try sampleImage(width: 1280, height: 720, type: .tiff)), at: sampleDate())
            let entry = try #require(try await fixture.store.entries(matching: "").first)
            #expect(entry.kind == .image(width: 1280, height: 720))
            #expect(entry.preview == "Image, 1280 × 720")
            guard case .image(let image) = try await fixture.store.content(of: entry.id) else {
                Issue.record("The entry has no image")
                return
            }
            #expect(image.starts(with: [0x89, 0x50, 0x4E, 0x47]))
        }
    }

    @Test(arguments: 1...8)
    func imageSizeFollowsTheOrientation(orientation: Int) async throws {
        try await withStoreFixture { fixture in
            let image = try sampleImage(width: 40, height: 30, orientation: orientation)
            try await fixture.store.add(.image(image), at: sampleDate())
            let entry = try #require(try await fixture.store.entries(matching: "").first)
            #expect(entry.kind == (orientation < 5 ? .image(width: 40, height: 30) : .image(width: 30, height: 40)))
        }
    }

    @Test func skipsImagesThatAreTooLargeOrUnreadable() async throws {
        try await withStoreFixture { fixture in
            let image = try sampleImage(width: 4, height: 3, type: .png)
            try await fixture.store.add(.image(image + Data(count: 20 * 1024 * 1024)), at: sampleDate())
            try await fixture.store.add(.image(Data("not an image".utf8)), at: sampleDate())
            #expect(try await fixture.previews() == [])
        }
    }

    @Test(arguments: [" ", "\n", "\t", "\r\n", "\u{A0}", "\u{3000}"])
    func previewSkipsALongBlankStart(blank: String) async throws {
        try await withStoreFixture { fixture in
            try await fixture.add(String(repeating: blank, count: 400) + "text")
            #expect(try await fixture.previews() == ["text"])
        }
    }

    @Test func addTellsWhetherTheContentWasSaved() async throws {
        try await withStoreFixture { fixture in
            let image = try sampleImage(width: 4, height: 3, type: .png)
            for content in [ClipboardContent.text("first"), .text("first"), .image(image), .image(image)] {
                #expect(try await fixture.store.add(content, at: sampleDate()))
            }
            let tooLarge = image + Data(count: 20 * 1024 * 1024)
            #expect(try await !fixture.store.add(.image(tooLarge), at: sampleDate()))
            #expect(try await !fixture.store.add(.image(Data("not an image".utf8)), at: sampleDate()))
        }
    }

    @Test func contentIsReturnedUnchanged() async throws {
        try await withStoreFixture { fixture in
            let text = "  Họp\n\tnhóm  "
            try await fixture.add(text)
            let entry = try #require(try await fixture.store.entries(matching: "").first)
            #expect(entry.preview == "Họp nhóm")
            #expect(try await fixture.store.content(of: entry.id) == .text(text))
            #expect(try await fixture.store.content(of: entry.id + 1) == nil)
        }
    }

    @Test(arguments: [
        ("https://example.com/a?b=c", true), (" HTTP://example.com\n", true),
        ("https://vi.wikipedia.org/wiki/Họp", true),
        ("see https://example.com", false), ("https://a.com https://b.com", false), ("ftp://example.com", false),
        ("https://", false), ("example.com", false),
    ])
    func onlyAWholeWebAddressIsALink(text: String, isLink: Bool) async throws {
        try await withStoreFixture { fixture in
            try await fixture.add(text)
            let kind = try await fixture.store.entries(matching: "").first?.kind
            #expect(kind == (isLink ? .link : .text))
        }
    }
}
