import Testing

@testable import GomCore

struct ClipboardSearchTests {
    @Test(arguments: ["hop", "Họp", "họp", "HOP", "Ho\u{323}p", "nhom hop", "Họp nhóm"])
    func marksAndCaseDoNotMatter(text: String) async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("Họp nhóm lúc 9 giờ", "nothing here")
            try await fixture.expect(text, finds: ["Họp nhóm lúc 9 giờ"])
        }
    }

    @Test func textWithoutMarksIsFoundWithMarks() async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("hop nhom", "duong")
            try await fixture.expect("Họp", finds: ["hop nhom"])
            try await fixture.expect("đường", finds: ["duong"])
        }
    }

    @Test(arguments: ["duong", "đường", "ĐƯỜNG", "đ", "d", "đi", "di"])
    func dWithStrokeMatchesD(text: String) async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("Đường đi", "nothing")
            try await fixture.expect(text, finds: ["Đường đi"])
        }
    }

    @Test func oneAndTwoCharactersAreFound() async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("Họp", "xyz", "Hà Nội")
            try await fixture.expect("h", finds: ["Hà Nội", "Họp"])
            try await fixture.expect("ho", finds: ["Họp"])
            try await fixture.expect("ọ", finds: ["Hà Nội", "Họp"])
            try await fixture.expect("q", finds: [])
        }
    }

    @Test func specialCharactersAreLiteral() async throws {
        try await withStoreFixture { fixture in
            try await fixture.add(
                "say \"hi\" now", "100% sure", "1000 sure", "a*b*c", "abbc", "snake_case", "snakeXcase", "C:\\dir",
                "it's (new) -x col:umn ^top")
            try await fixture.expect("\"", finds: ["say \"hi\" now"])
            try await fixture.expect("\"hi\"", finds: ["say \"hi\" now"])
            try await fixture.expect("%", finds: ["100% sure"])
            try await fixture.expect("0%", finds: ["100% sure"])
            try await fixture.expect("100%", finds: ["100% sure"])
            try await fixture.expect("*", finds: ["a*b*c"])
            try await fixture.expect("a*b", finds: ["a*b*c"])
            try await fixture.expect("abb*", finds: [])
            try await fixture.expect("_", finds: ["snake_case"])
            try await fixture.expect("e_c", finds: ["snake_case"])
            try await fixture.expect("\\", finds: ["C:\\dir"])
            for text in ["\"\u{200D}", "\"\u{200D}hi", "%\u{200D}"] {
                try await fixture.expect(text, finds: [])
            }
            for text in ["it's", "(new)", "-x", "col:umn", "^top", "(new) -x"] {
                try await fixture.expect(text, finds: ["it's (new) -x col:umn ^top"])
            }
        }
    }

    @Test func operatorsAreOrdinaryWords() async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("harbor", "garden", "harbor not garden", "near or and")
            try await fixture.expect("harbor NOT garden", finds: ["harbor not garden"])
            try await fixture.expect("harbor OR garden", finds: ["harbor not garden"])
            try await fixture.expect("NEAR AND", finds: ["near or and"])
        }
    }

    @Test func severalWordsMustAllMatchInAnyOrder() async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("the harbor and the garden", "the harbor", "the garden is ok")
            try await fixture.expect("garden harbor", finds: ["the harbor and the garden"])
            try await fixture.expect("ok gard", finds: ["the garden is ok"])
            try await fixture.expect("ok harbor", finds: [])
            try await fixture.expect("  harbor \n", finds: ["the harbor", "the harbor and the garden"])
        }
    }

    @Test func nullCharacterInTheQueryIsIgnored() async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("harbor", "garden")
            for text in ["har\0bor", "\0harbor", "harbor\0", "h\0a"] {
                try await fixture.expect(text, finds: ["harbor"])
            }
            try await fixture.expect("\0", finds: ["garden", "harbor"])
        }
    }

    @Test(arguments: [" ", "a", "ab ", "abc", "\" ", "word word2 "])
    func longQueryDoesNotFail(text: String) async throws {
        try await withStoreFixture { fixture in
            try await fixture.add("something else")
            _ = try await fixture.previews(for: String(repeating: text, count: 5000))
        }
    }

    @Test func listIsCappedAtTheNewest200() async throws {
        try await withStoreFixture { fixture in
            for number in 1...205 {
                try await fixture.store.add(.text("entry \(number)"), at: sampleDate(second: number))
            }
            for text in ["", "entry", "en"] {
                let previews = try await fixture.previews(for: text)
                #expect(previews.count == 200)
                #expect(previews.first == "entry 205")
                #expect(previews.last == "entry 6")
            }
        }
    }
}
