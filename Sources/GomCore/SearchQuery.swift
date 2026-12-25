import Foundation

struct SearchQuery {
    // SQLite refuses an expression with too many terms.
    private static let lengthLimit = 500
    private static let trigramLength = 3

    let matchExpression: String?
    let likePatterns: [String]

    init(_ text: String) {
        // FTS5 reads a query only up to the first null character.
        let input = text.prefix(Self.lengthLimit).replacingScalars("\0", with: "")
        let words = input.foldedForSearch.split(whereSeparator: \.isWhitespace)
        let longWords = words.filter { $0.unicodeScalars.count >= Self.trigramLength }
        let shortWords = words.filter { $0.unicodeScalars.count < Self.trigramLength }
        let phrases = longWords.map { "\"\($0.replacingScalars("\"", with: "\"\""))\"" }
        matchExpression = phrases.isEmpty ? nil : phrases.joined(separator: " AND ")
        likePatterns = shortWords.map { "%\(Self.escaped($0))%" }
    }

    private static func escaped(_ word: Substring) -> String {
        word.replacingScalars("\\", with: "\\\\").replacingScalars("%", with: "\\%").replacingScalars("_", with: "\\_")
    }
}

extension String {
    var foldedForSearch: String {
        folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).replacingScalars("đ", with: "d")
    }
}

extension StringProtocol {
    // A quote with an invisible joiner after it is another Character, but SQLite still sees the quote.
    fileprivate func replacingScalars(_ scalar: String, with replacement: String) -> String {
        replacingOccurrences(of: scalar, with: replacement, options: .literal)
    }
}
