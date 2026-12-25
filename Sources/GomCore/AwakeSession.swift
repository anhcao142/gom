import Foundation

public enum AwakeDuration: Sendable {
    case indefinite
    case minutes(Int)
    case hours(Int)

    public static let minuteGroups: [[AwakeDuration]] = [
        [.minutes(5)],
        [.minutes(10), .minutes(15)],
        [.minutes(20), .minutes(25)],
        [.minutes(30), .minutes(35)],
        [.minutes(40), .minutes(45)],
        [.minutes(50), .minutes(55)],
    ]
    public static let hourChoices: [AwakeDuration] = (Array(1...10) + [12, 24]).map(AwakeDuration.hours)

    public var title: String {
        switch self {
        case .indefinite: "Indefinitely"
        case .minutes(let count): "\(count) minutes"
        case .hours(1): "1 hour"
        case .hours(let count): "\(count) hours"
        }
    }

    var length: TimeInterval? {
        switch self {
        case .indefinite: nil
        case .minutes(let count): TimeInterval(count * 60)
        case .hours(let count): TimeInterval(count * 3600)
        }
    }
}

public struct AwakeSession: Sendable {
    private let duration: AwakeDuration
    private let end: Date?

    public init(duration: AwakeDuration, start: Date) {
        self.duration = duration
        end = duration.length.map { start + $0 }
    }

    public var isTimed: Bool {
        end != nil
    }

    public func hasEnded(at now: Date) -> Bool {
        guard let end else { return false }
        return now >= end
    }

    public func title(timeFormat: Date.FormatStyle) -> String {
        guard let end else { return "Awake until you stop it" }
        return "Awake for \(duration.title), until \(end.formatted(timeFormat))"
    }

    public func countdown(at now: Date) -> String {
        guard let end else { return "∞" }
        let seconds = Int(max(0, end.timeIntervalSince(now)).rounded(.up))
        return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }
}
