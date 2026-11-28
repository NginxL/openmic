import XCTest
@testable import Dictate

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
        XCTEqual(Replacements.apply(r, to: "a"), "c")
    }

    func testTemplateCharactersAreLiteral() {
        let r = [Rule(from: "price", to: "$1 \\0")]
        XCTEqual(Replacements.apply(r, to: "price"), "$1 \\0")
    }

    func testEmptyRuleIsSkipped() {
        XCTEqual(Replacements.apply([Rule(from: " ", to: "x")], to: "a b"), "a b")
    }
}

private func XCTEqual(_ a: String, _ b: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(a, b, file: file, line: line)
}

final class SnippetsTests: XCTestCase {
    let s = [Snippet(trigger: "my email", text: "me@example.com")]

    func testWholeTranscriptMatchIgnoresCaseAndPunctuation() {
        XCTAssertEqual(Snippets.match(s, "My email."), "me@example.com")
    }

    func testPhraseInsideSentenceIsReplaced() {
        XCTAssertEqual(Snippets.apply(s, to: "Send it to My Email please."), "Send it to me@example.com please.")
    }

    func testWholeTranscriptDropsPunctuation() {
        XCTAssertEqual(Snippets.apply(s, to: "My email."), "me@example.com")
    }

    func testTriggerInsideAWordDoesNotMatch() {
        XCTAssertEqual(Snippets.apply(s, to: "dummy emails"), "dummy emails")
    }

    func testEmptyTranscriptDoesNotMatch() {
        XCTAssertNil(Snippets.match([Snippet(trigger: "", text: "x")], "."))
    }
}
