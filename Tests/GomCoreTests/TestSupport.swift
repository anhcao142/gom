import AppKit
import Testing
import UniformTypeIdentifiers

@testable import GomCore

struct StoreFixture {
    let folder: URL
    let store: ClipboardStore

    var file: URL { folder.appending(path: "clipboard.sqlite", directoryHint: .notDirectory) }

    init(root: URL) throws {
        folder = root.appending(path: "Gom", directoryHint: .isDirectory)
        try PrivateFolder.create(at: folder)
        store = ClipboardStore(file: folder.appending(path: "clipboard.sqlite", directoryHint: .notDirectory))
    }

    func add(_ texts: String...) async throws {
        for (index, text) in texts.enumerated() {
            try await store.add(.text(text), at: sampleDate(second: index))
        }
    }

    func previews(for text: String = "") async throws -> [String] {
        try await store.entries(matching: text).map(\.preview)
    }

    func expect(
        _ text: String, finds previews: [String], sourceLocation: SourceLocation = #_sourceLocation
    ) async throws {
        let found = try await self.previews(for: text)
        #expect(found == previews, "\(text)", sourceLocation: sourceLocation)
    }

    func storedBytes() throws -> Data {
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        return try files.reduce(into: Data()) { bytes, file in bytes += try Data(contentsOf: file) }
    }
}

extension ClipboardStore {
    func integers(_ sql: String) throws -> [Int64] {
        try database().rows(sql) { $0.integer(0) }
    }

    func execute(_ sql: String) throws {
        try database().execute(sql)
    }
}

func sampleDate(day: Int = 0, second: Int = 0) -> Date {
    Date(timeIntervalSince1970: 1_800_000_000 + Double(day) * 86_400 + Double(second))
}

func withStoreFixture<Value>(_ body: (StoreFixture) async throws -> Value) async throws -> Value {
    let root = FileManager.default.temporaryDirectory
        .appending(path: "gom-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    return try await body(StoreFixture(root: root))
}

@MainActor
func withPasteboard<Value>(_ body: (NSPasteboard) throws -> Value) rethrows -> Value {
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    return try body(pasteboard)
}

func sampleImage(width: Int, height: Int, type: NSBitmapImageRep.FileType) throws -> Data {
    let bitmap = try #require(
        NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    return try #require(bitmap.representation(using: type, properties: [:]))
}

func sampleImage(width: Int, height: Int, orientation: Int) throws -> Data {
    let image = try sampleImage(width: width, height: height, type: .jpeg)
    let source = try #require(CGImageSourceCreateWithData(image as CFData, nil))
    let oriented = NSMutableData()
    let destination = try #require(
        CGImageDestinationCreateWithData(oriented, UTType.jpeg.identifier as CFString, 1, nil))
    let properties = [kCGImagePropertyOrientation: orientation] as CFDictionary
    CGImageDestinationAddImageFromSource(destination, source, 0, properties)
    try #require(CGImageDestinationFinalize(destination))
    return oriented as Data
}
