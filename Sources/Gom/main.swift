import AppKit
import os

let dataFolder = URL.applicationSupportDirectory.appending(path: "Gom", directoryHint: .isDirectory)
do {
    guard try InstanceLock.acquire(in: dataFolder) else {
        logger.notice("Another copy of Gom is running")
        exit(EXIT_SUCCESS)
    }
} catch {
    logger.error("Data folder could not be locked: \(error, privacy: .public)")
    exit(EXIT_FAILURE)
}

let appDelegate = AppDelegate(dataFolder: dataFolder)
NSApplication.shared.delegate = appDelegate
NSApplication.shared.run()
