import XCTest
@testable import AnticipeEngine

final class RuleSentenceTests: XCTestCase {
    /// A rule written back as a sentence is read back the same way.
    func testSentenceRoundTrip() {
        let v = Vocabulary.french
        let sentence = v.sentence(keywords: ["cleaning", "tidy day"], action: "tidy up the house", level: .urgent)
        let draft = RuleParser.parse(sentence, vocabulary: v)
        XCTAssertEqual(draft.keywords, ["cleaning", "tidy day"])
        XCTAssertEqual(draft.action, "tidy up the house")
        XCTAssertEqual(draft.level, .urgent)
    }

    func testElisionBeforeAVowel() {
        let sentence = Vocabulary.french.sentence(keywords: ["party"], action: "order a cake", level: .normal)
        XCTAssertEqual(RuleParser.parse(sentence).action, "order a cake")
    }
}
