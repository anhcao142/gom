import Foundation
import GomCore
import System

enum InstanceLock {
    static func acquire(in folder: URL) throws -> Bool {
        try PrivateFolder.create(at: folder)
        let lockFile = folder.appending(path: ".lock", directoryHint: .notDirectory)
        // The file stays open because macOS frees the lock when the process exits, even after a crash.
        let descriptor = try FileDescriptor.open(
            FilePath(lockFile.path(percentEncoded: false)),
            .readWrite,
            options: [.create, .closeOnExec],
            permissions: .ownerReadWrite)
        if flock(descriptor.rawValue, LOCK_EX | LOCK_NB) == 0 {
            return true
        }
        let lockError = Errno(rawValue: errno)
        try descriptor.close()
        guard lockError == .wouldBlock else { throw lockError }
        return false
    }
}
