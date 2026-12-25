import Foundation
import GomCore
import IOKit.pwr_mgt

@MainActor
final class KeepAwake {
    private(set) var session: AwakeSession?
    private var assertionID: IOPMAssertionID?

    func start(_ duration: AwakeDuration) throws {
        if assertionID == nil {
            assertionID = try Self.newAssertion()
        }
        session = AwakeSession(duration: duration, start: .now)
    }

    func stop() {
        session = nil
        guard let assertionID else { return }
        let result = IOPMAssertionRelease(assertionID)
        if result != kIOReturnSuccess {
            logger.error("Keep awake was not released: \(result, privacy: .public)")
        }
        self.assertionID = nil
    }

    private static func newAssertion() throws -> IOPMAssertionID {
        var assertionID = IOPMAssertionID(0)
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Gom keep awake" as CFString,
            &assertionID)
        guard result == kIOReturnSuccess else { throw NSError(domain: NSMachErrorDomain, code: Int(result)) }
        return assertionID
    }
}
