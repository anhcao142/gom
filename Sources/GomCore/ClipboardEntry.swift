import Foundation

public struct ClipboardEntry: Sendable {
    public enum Kind: Equatable, Sendable {
        case text
        case link
        case image(width: Int, height: Int)
    }

    public let id: Int64
    public let kind: Kind
    public let copyDate: Date
    let beginning: String

    public var preview: String {
        if case .image(let width, let height) = kind {
            return "Image, \(width) × \(height)"
        }
        return beginning.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func isLink(_ text: String) -> Bool {
        let link = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasWebScheme = ["http://", "https://"].contains { link.prefix($0.count).lowercased() == $0 }
        guard hasWebScheme, !link.contains(where: \.isWhitespace) else { return false }
        return URL(string: link)?.host()?.isEmpty == false
    }
}
