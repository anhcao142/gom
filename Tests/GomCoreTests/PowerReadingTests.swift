import Foundation
import Testing

@testable import GomCore

struct PowerReadingTests {
    private func lines(rated: Int?, millivolts: NSNumber? = 12646, milliamps: NSNumber?) -> [String] {
        PowerReading(ratedWatts: rated, millivolts: millivolts, milliamps: milliamps).lines
    }

    @Test func currentIsReadAsSigned() {
        #expect(PowerReading.signed(NSNumber(value: Int64(1479))) == 1479)
        #expect(PowerReading.signed(NSNumber(value: Int64(-2315))) == -2315)
        #expect(PowerReading.signed(NSNumber(value: UInt64(18_446_744_073_709_549_301))) == -2315)
        #expect(PowerReading.signed(0) == 0)
    }

    @Test func chargingShowsTheRatingAndThePowerIntoTheBattery() {
        #expect(lines(rated: 65, milliamps: 1479) == ["65W", "+19W"])
    }

    @Test func dischargingShowsOneLine() {
        #expect(lines(rated: nil, milliamps: -950) == ["\u{2212}12W"])
        let unsigned = NSNumber(value: UInt64(bitPattern: -950))
        #expect(lines(rated: nil, milliamps: unsigned) == ["\u{2212}12W"])
    }

    @Test func weakChargerCanStillDrainTheBattery() {
        #expect(lines(rated: 20, milliamps: -950) == ["20W", "\u{2212}12W"])
    }

    @Test(arguments: [0, 30, -30])
    func powerThatRoundsToZeroHasNoSign(milliamps: Int) {
        #expect(lines(rated: 65, milliamps: NSNumber(value: milliamps)) == ["65W", "0W"])
        #expect(lines(rated: nil, milliamps: NSNumber(value: milliamps)) == ["0W"])
    }

    @Test func unknownRatingShowsOnlyTheBattery() {
        #expect(lines(rated: nil, milliamps: 1479) == ["+19W"])
    }

    @Test func withoutBatteryDataThereAreNoWatts() {
        #expect(lines(rated: 65, milliamps: nil) == [])
        #expect(lines(rated: 65, millivolts: nil, milliamps: 1479) == [])
    }
}
