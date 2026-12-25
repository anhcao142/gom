import Foundation
import Testing

@testable import GomCore

struct AppUpdateTests {
    private func withFolder(_ body: (URL) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "gom-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder)
    }

    private func addBundle(_ name: String, content: String, to folder: URL) throws -> URL {
        let bundle = folder.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: bundle, withIntermediateDirectories: true)
        try Data(content.utf8).write(to: bundle.appending(path: "content"))
        return bundle
    }

    private func content(of bundle: URL) throws -> String {
        try String(contentsOf: bundle.appending(path: "content"), encoding: .utf8)
    }

    private func names(in folder: URL) throws -> Set<String> {
        Set(try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false)))
    }

    private func codesign(_ arguments: String...) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/codesign")
        process.arguments = arguments
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }

    @Test(arguments: [
        ("0.1.0", "0.1.0", false), ("0.1.1", "0.1.0", true), ("0.2.0", "0.1.0", true), ("0.0.9", "0.1.0", false),
        ("0.10.0", "0.9.0", true), ("0.9.0", "0.10.0", false), ("1.0.0", "0.9.9", true),
    ])
    func onlyAHigherVersionIsNewer(version: String, current: String, isNewer: Bool) throws {
        #expect(try AppUpdate.isNewer(version, than: current) == isNewer)
    }

    @Test(arguments: ["", "1", "0.1", "0.1.0.0", "0.1.x", "0.1.x.0", "v0.1.0", "0.1.-1", "0..1"])
    func versionThatIsNotThreeNumbersIsAnError(text: String) {
        #expect(throws: UpdateError.self) { try AppUpdate.isNewer(text, than: "0.1.0") }
        #expect(throws: UpdateError.self) { try AppUpdate.isNewer("0.1.0", than: text) }
    }

    @Test func swapExchangesTheBundles() throws {
        try withFolder { folder in
            let bundle = try addBundle("Gom.app", content: "old", to: folder)
            let newBundle = try addBundle("new", content: "new", to: folder)

            try AppUpdate.swap(bundle, newBundle)

            #expect(try content(of: bundle) == "new")
            #expect(try content(of: newBundle) == "old")
        }
    }

    @Test func failedSwapKeepsTheOldBundle() throws {
        try withFolder { folder in
            let bundle = try addBundle("Gom.app", content: "old", to: folder)

            #expect(throws: UpdateError.self) {
                try AppUpdate.swap(bundle, folder.appending(path: "new"))
            }

            #expect(try content(of: bundle) == "old")
        }
    }

    @Test func folderThatIsNotAnAppIsLeftAlone() throws {
        try withFolder { folder in
            let bundle = try addBundle("debug", content: "old", to: folder)
            let app = try addBundle("Gom.app", content: "new", to: folder)

            #expect(throws: UpdateError.self) { try AppUpdate.install(app, over: bundle) }

            #expect(try content(of: bundle) == "old")
            #expect(try names(in: folder) == ["debug", "Gom.app"])
        }
    }

    @Test func linkToAnAppIsRefused() throws {
        try withFolder { folder in
            let bundle = try addBundle("Gom.app", content: "old", to: folder)
            let target = try addBundle("Other.app", content: "new", to: folder)
            let link = folder.appending(path: "download/Gom.app", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(
                at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: target.path)

            try AppUpdate.requireFolder(target)
            #expect(throws: UpdateError.self) { try AppUpdate.requireFolder(link) }
            #expect(throws: UpdateError.self) { try AppUpdate.requireFolder(folder.appending(path: "missing.app")) }
            #expect(throws: UpdateError.self) { try AppUpdate.install(link, over: bundle) }

            #expect(try content(of: bundle) == "old")
        }
    }

    @Test func appSignedByAnyoneElseIsNotInstalled() throws {
        try withFolder { folder in
            let bundle = try addBundle("Gom.app", content: "old", to: folder)
            let download = folder.appending(path: "download/Gom.app", directoryHint: .isDirectory)
            let contents = download.appending(path: "Contents", directoryHint: .isDirectory)
            let programs = contents.appending(path: "MacOS", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: programs, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: URL(filePath: "/usr/bin/true"), to: programs.appending(path: "Gom"))
            let info: NSDictionary = [
                "CFBundleExecutable": "Gom", "CFBundleIdentifier": "io.github.anhcao142.gom",
                "CFBundlePackageType": "APPL", "CFBundleShortVersionString": "9.0.0",
            ]
            try info.write(to: contents.appending(path: "Info.plist"))
            let path = download.path(percentEncoded: false)
            #expect(try codesign("--force", "--sign", "-", path) == 0)
            #expect(try codesign("--verify", "--strict", path) == 0)
            #expect(try AppUpdate.version(of: download) == "9.0.0")

            #expect(throws: UpdateError.self) { try AppUpdate.verify(download) }
            #expect(throws: UpdateError.self) { try AppUpdate.install(download, over: bundle) }

            #expect(try content(of: bundle) == "old")
            #expect(try names(in: folder) == ["Gom.app", "download"])
        }
    }
}
