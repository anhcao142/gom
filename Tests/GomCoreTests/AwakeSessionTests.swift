import Foundation
import Testing

@testable import GomCore

struct AwakeSessionTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func timeFormat(_ locale: String) -> Date.FormatStyle {
        Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: locale), timeZone: .gmt)
    }

    @Test func endsAtItsEndTimeAndNotBefore() {
        let session = AwakeSession(duration: .hours(1), start: start)
        #expect(!session.hasEnded(at: start))
        #expect(!session.hasEnded(at: start + 3599.9))
        #expect(session.hasEnded(at: start + 3600))
        #expect(session.hasEnded(at: start + 8 * 3600))
    }

    @Test func indefiniteSessionNeverEnds() {
        let session = AwakeSession(duration: .indefinite, start: start)
        #expect(!session.hasEnded(at: .distantFuture))
        #expect(session.title(at: start, timeFormat: timeFormat("en_GB")) == "Awake until you stop it")
    }

    @Test func titleHasTheTimeLeftAndTheEndInTheTimeFormatOfTheLocale() {
        let session = AwakeSession(duration: .minutes(20), start: start + 13 * 3600 + 20 * 60)
        let now = start + 13 * 3600 + 30 * 60 + 13
        #expect(session.title(at: now, timeFormat: timeFormat("en_GB")) == "0:09:47 left, until 21:40")
        #expect(session.title(at: now, timeFormat: timeFormat("en_US")) == "0:09:47 left, until 9:40\u{202F}PM")
    }

    @Test(
        arguments: [
            (0, "24:00:00"), (28, "23:59:32"), (28.4, "23:59:32"), (23 * 3600, "1:00:00"), (86_399.5, "0:00:01"),
            (90_000, "0:00:00"),
        ] as [(TimeInterval, String)])
    func timeLeftCountsDownToZero(seconds: TimeInterval, timeLeft: String) {
        let session = AwakeSession(duration: .hours(24), start: start)
        #expect(session.title(at: start + seconds, timeFormat: timeFormat("en_GB")).hasPrefix("\(timeLeft) left, "))
    }

    @Test func choicesHaveTheirTitles() {
        let minutes = AwakeDuration.minuteGroups.map { $0.map(\.title) }
        #expect(minutes.first == ["5 minutes"])
        #expect(minutes.last == ["50 minutes", "55 minutes"])
        #expect(minutes.flatMap(\.self).count == 11)
        let hours = AwakeDuration.hourChoices.map(\.title)
        #expect(hours.prefix(2) == ["1 hour", "2 hours"])
        #expect(hours.suffix(3) == ["10 hours", "12 hours", "24 hours"])
        #expect(hours.count == 12)
    }
}
