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
        #expect(session.countdown(at: start) == "∞")
        #expect(session.title(timeFormat: timeFormat("en_GB")) == "Awake until you stop it")
    }

    @Test func titleHasTheDurationAndTheEndInTheTimeFormatOfTheLocale() {
        let afternoon = start + 8 * 3600 + 20 * 60
        let hour = AwakeSession(duration: .hours(1), start: afternoon)
        #expect(hour.title(timeFormat: timeFormat("en_GB")) == "Awake for 1 hour, until 17:20")
        #expect(hour.title(timeFormat: timeFormat("en_US")) == "Awake for 1 hour, until 5:20\u{202F}PM")
        let minutes = AwakeSession(duration: .minutes(25), start: afternoon)
        #expect(minutes.title(timeFormat: timeFormat("en_GB")) == "Awake for 25 minutes, until 16:45")
    }

    @Test func countdownStartsAtTheDurationAndStopsAtZero() {
        let session = AwakeSession(duration: .hours(1), start: start)
        #expect(session.countdown(at: start) == "1:00:00")
        #expect(session.countdown(at: start + 28) == "0:59:32")
        #expect(session.countdown(at: start + 28.4) == "0:59:32")
        #expect(session.countdown(at: start + 3599.5) == "0:00:01")
        #expect(session.countdown(at: start + 4000) == "0:00:00")
        #expect(AwakeSession(duration: .hours(24), start: start).countdown(at: start) == "24:00:00")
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
