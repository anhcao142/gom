import Foundation

public struct PowerReading: Sendable {
    private let ratedWatts: Int?
    private let batteryWatts: Double?

    public init(ratedWatts: Int?, millivolts: NSNumber?, milliamps: NSNumber?) {
        self.ratedWatts = ratedWatts
        guard let millivolts, let milliamps else {
            batteryWatts = nil
            return
        }
        batteryWatts = millivolts.doubleValue * Double(Self.signed(milliamps)) / 1_000_000
    }

    public var lines: [String] {
        guard let batteryWatts else { return [] }
        let batteryLine = Self.signedText(Int(batteryWatts.rounded()))
        guard let ratedWatts else { return [batteryLine] }
        return ["\(ratedWatts)W", batteryLine]
    }

    static func signed(_ milliamps: NSNumber) -> Int64 {
        // The registry can return a negative current as an unsigned number in two's complement.
        Int64(bitPattern: milliamps.uint64Value)
    }

    private static func signedText(_ watts: Int) -> String {
        if watts == 0 { return "0W" }
        let sign = watts > 0 ? "+" : "\u{2212}"
        return "\(sign)\(watts.magnitude)W"
    }
}
