import Foundation
import os

private let logger = Logger(subsystem: "io.github.anhcao142.gom", category: "update")

public struct UpdateError: LocalizedError {
    private let reason: String

    public init(_ reason: String) {
        self.reason = reason
    }

    public var errorDescription: String? { reason }
}

public struct AppUpdate {
    private static let releaseURL = "https://github.com/anhcao142/gom/releases/latest/download/Gom.zip"
    private static let downloadSecondLimit = "60"
    private static let downloadByteLimit = "52428800"
    private static let signatureRequirement = """
        identifier "io.github.anhcao142.gom" and certificate leaf = H"513C9E1A6DFAE26A6740BBE98CDF8E906F353CE9"
        """

    public let version: String
    private let app: URL

    public init(downloadedTo folder: URL) throws {
        #if !arch(arm64)
            throw UpdateError("Updates are built for Apple silicon only. Please build the new version yourself.")
        #endif
        let archive = folder.appending(path: "Gom.zip", directoryHint: .notDirectory)
        try Self.download(to: archive)
        try Self.run(
            "/usr/bin/ditto", ["-xk", archive.path, folder.path],
            failure: "The download could not be unpacked.")
        app = folder.appending(path: "Gom.app", directoryHint: .isDirectory)
        try Self.verify(app)
        version = try Self.version(of: app)
    }

    public func isNewer(than current: String) throws -> Bool {
        try Self.isNewer(version, than: current)
    }

    public func install(over bundle: URL) throws {
        try Self.install(app, over: bundle)
    }

    static func isNewer(_ version: String, than current: String) throws -> Bool {
        let currentNumbers = try numbers(in: current)
        return currentNumbers.lexicographicallyPrecedes(try numbers(in: version))
    }

    static func install(_ app: URL, over bundle: URL) throws {
        guard bundle.pathExtension == "app" else {
            throw UpdateError("Gom is not running from an app that can be replaced.")
        }
        // The user can take long to answer, so the check from before the question no longer counts.
        try verify(app)
        try swap(bundle, app)
    }

    static func swap(_ bundle: URL, _ newBundle: URL) throws {
        guard renamex_np(newBundle.path, bundle.path, UInt32(RENAME_SWAP)) == 0 else {
            logger.error("New version was not put in place: \(errno, privacy: .public)")
            throw UpdateError("The new version could not be put in place.")
        }
    }

    static func verify(_ app: URL) throws {
        try requireFolder(app)
        try run(
            "/usr/bin/codesign", ["--verify", "--strict", "-R=\(signatureRequirement)", app.path],
            failure: "The new version did not pass the signature check.")
    }

    static func requireFolder(_ app: URL) throws {
        let attributes = try? FileManager.default.attributesOfItem(atPath: app.path)
        guard attributes?[.type] as? FileAttributeType == .typeDirectory else {
            throw UpdateError("The download is not an app.")
        }
    }

    private static func download(to archive: URL) throws {
        try run(
            "/usr/bin/curl",
            [
                "--fail", "--silent", "--show-error", "--location",
                "--proto", "=https", "--proto-redir", "=https",
                "--max-time", downloadSecondLimit,
                "--max-filesize", downloadByteLimit,
                "--output", archive.path,
                releaseURL,
            ],
            failure: "The latest version could not be downloaded.")
    }

    static func version(of app: URL) throws -> String {
        let info = app.appending(path: "Contents/Info.plist", directoryHint: .notDirectory)
        let properties = NSDictionary(contentsOf: info)
        guard let version = properties?["CFBundleShortVersionString"] as? String else {
            throw UpdateError("The version of the download could not be read.")
        }
        return version
    }

    private static func numbers(in version: String) throws -> [UInt32] {
        let numbers = version.split(separator: ".", omittingEmptySubsequences: false).map { UInt32($0) }
        guard numbers.count == 3, !numbers.contains(nil) else {
            throw UpdateError("\"\(version)\" is not a version Gom can read.")
        }
        return numbers.compactMap(\.self)
    }

    private static func run(_ tool: String, _ arguments: [String], failure: String) throws {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = output
        do {
            try process.run()
        } catch {
            logger.error("\(tool, privacy: .public) did not start: \(error, privacy: .public)")
            throw UpdateError(failure)
        }
        let details = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            logger.error("\(tool, privacy: .public) failed: \(details, privacy: .public)")
            throw UpdateError(failure)
        }
    }
}
