import AppKit
import GomCore

@MainActor
final class Updater {
    private nonisolated static let reopenScript =
        #"while kill -0 "$1" 2>/dev/null; do /bin/sleep 0.2; done; exec /usr/bin/open "$2""#

    private var isRunning = false

    func start() {
        guard !isRunning else { return }
        isRunning = true
        Thread.detachNewThread {
            let isRestarting = Self.update()
            Task { @MainActor in
                if isRestarting {
                    NSApp.terminate(nil)
                } else {
                    self.isRunning = false
                }
            }
        }
    }

    private nonisolated static func update() -> Bool {
        logger.notice("Update check started")
        let bundle = Bundle.main.bundleURL
        do {
            guard try installUpdate(over: bundle) else { return false }
        } catch {
            logger.error("Update failed: \(error.localizedDescription, privacy: .public)")
            SystemAlert.show("Could not update Gom", error.localizedDescription)
            return false
        }
        do {
            try reopenAfterExit(bundle)
            return true
        } catch {
            logger.error("Restart failed: \(error, privacy: .public)")
            SystemAlert.show(
                "Could not restart Gom", "The update is installed. Please quit Gom and open it again.")
            return false
        }
    }

    private nonisolated static func installUpdate(over bundle: URL) throws -> Bool {
        guard let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String else {
            throw UpdateError("Gom is not running from an app that can be replaced.")
        }
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "gom-update-\(UUID().uuidString)", directoryHint: .isDirectory)
        try PrivateFolder.create(at: folder)
        defer { remove(folder) }

        let update = try AppUpdate(downloadedTo: folder)
        logger.notice("Update check found version \(update.version, privacy: .public)")
        let currentVersion = "You have version \(current)."
        guard try update.isNewer(than: current) else {
            SystemAlert.show("Gom is up to date", currentVersion)
            return false
        }
        let isAccepted = SystemAlert.ask(
            "Gom \(update.version) is available", currentVersion, confirm: "Update and Restart", cancel: "Later")
        guard isAccepted else { return false }
        try update.install(over: bundle)
        logger.notice("Update installed: \(update.version, privacy: .public)")
        return true
    }

    private nonisolated static func remove(_ folder: URL) {
        do {
            try FileManager.default.removeItem(at: folder)
        } catch {
            logger.error("Temporary update folder was not deleted: \(error, privacy: .public)")
        }
    }

    private nonisolated static func reopenAfterExit(_ bundle: URL) throws {
        let helper = Process()
        helper.executableURL = URL(filePath: "/bin/sh")
        helper.arguments = [
            "-c", reopenScript, "sh", String(ProcessInfo.processInfo.processIdentifier),
            bundle.path(percentEncoded: false),
        ]
        try helper.run()
    }
}
