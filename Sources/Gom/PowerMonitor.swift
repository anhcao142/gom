import Foundation
import GomCore
import IOKit.ps

@MainActor
final class PowerMonitor {
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
    }

    func start() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        let source = IOPSNotificationCreateRunLoopSource(
            { context in
                guard let context else { return }
                let monitor = Unmanaged<PowerMonitor>.fromOpaque(context).takeUnretainedValue()
                MainActor.assumeIsolated { monitor.onChange() }
            }, context)
        guard let source else {
            logger.error("Power changes could not be observed")
            return
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), source.takeRetainedValue(), .commonModes)
    }

    func reading() -> PowerReading {
        let adapter = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any]
        let battery = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        defer { IOObjectRelease(battery) }
        return PowerReading(
            ratedWatts: adapter?[kIOPSPowerAdapterWattsKey] as? Int,
            millivolts: Self.number("Voltage", of: battery),
            milliamps: Self.number("InstantAmperage", of: battery))
    }

    private static func number(_ key: String, of service: io_service_t) -> NSNumber? {
        let property = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)
        return property?.takeRetainedValue() as? NSNumber
    }
}
