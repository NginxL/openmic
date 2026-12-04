import XCTest
@testable import OpenMic

final class ReplacementsTests: XCTestCase {
    func testWholeWordSkipsInsideWords() {
        let r = [Rule(from: "ai", to: "AI")]
        XCTEqual(Replacements.apply(r, to: "I said ai is fine"), "I said AI is fine")
    }

    func testIgnoresCaseByDefault() {
        let r = [Rule(from: "chat gpt", to: "ChatGPT")]
        XCTEqual(Replacements.apply(r, to: "Chat GPT and chat gpt."), "ChatGPT and ChatGPT.")
    }

    func testCaseSensitive() {
        let r = [Rule(from: "Go", to: "Golang", caseSensitive: true)]
        XCTEqual(Replacements.apply(r, to: "go Go"), "go Golang")
    }

    func testPartialWordWhenWholeWordOff() {
        let r = [Rule(from: "colour", to: "color", wholeWord: false)]
        XCTEqual(Replacements.apply(r, to: "colours"), "colors")
    }

    func testRulesRunInOrder() {
        let r = [Rule(from: "a", to: "b"), Rule(from: "b", to: "c")]
        XCTEqual(Replacements.apply(r, to: "x a"), "x c")
    }

    func testTemplateCharactersAreLiteral() {
        let r = [Rule(from: "price", to: "$1 \\0")]
        XCTEqual(Replacements.apply(r, to: "price"), "$1 \\0")
    }

    func testEmptyRuleIsSkipped() {
        XCTEqual(Replacements.apply([Rule(from: " ", to: "x")], to: "a b"), "a b")
    }

    func testFillerPassOffLeavesTranscriptUnchanged() {
        let raw = "So, um, I think uh this works."
        XCTAssertEqual(Replacements.processTranscript(raw, rules: [], removeFillers: false), raw)
    }

    func testFillerPassRemovesWholeWordsAndTidiesCommas() {
        let raw = "So, um, I think uh the umbrella is useful."
        XCTAssertEqual(
            Replacements.processTranscript(raw, rules: [], removeFillers: true),
            "So, I think the umbrella is useful."
        )
    }

    func testFillerPassHandlesEveryFillerAndSentenceEdges() {
        for filler in ["um", "uh", "erm", "uhm"] {
            XCTAssertEqual(
                Replacements.processTranscript("\(filler.capitalized), I think, \(filler).", rules: [], removeFillers: true),
                "I think.",
                "filler: \(filler)"
            )
        }
    }
}

private func XCTEqual(_ a: String, _ b: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(a, b, file: file, line: line)
}

final class ShortcutTests: XCTestCase {
    let r = [Rule(from: "my email", to: "me@example.com")]

    func testPhraseInsideSentenceIsReplaced() {
        XCTAssertEqual(Replacements.apply(r, to: "Send it to My Email please."), "Send it to me@example.com please.")
    }

    func testWholeTranscriptDropsPunctuation() {
        XCTAssertEqual(Replacements.apply(r, to: "My email."), "me@example.com")
    }

    func testPhraseInsideAWordDoesNotMatch() {
        XCTAssertEqual(Replacements.apply(r, to: "dummy emails"), "dummy emails")
    }
}
