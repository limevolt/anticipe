import XCTest
@testable import AnticipeEngine

final class MonthDelayTests: XCTestCase {
    func testAddingMonthsKeepsTheDayWithinTheMonth() {
        XCTAssertEqual(LocalDate(2026, 12, 5).adding(months: -1), LocalDate(2026, 11, 5))
        XCTAssertEqual(LocalDate(2026, 1, 15).adding(months: -2), LocalDate(2025, 11, 15))
        XCTAssertEqual(LocalDate(2026, 3, 31).adding(months: -1), LocalDate(2026, 2, 28))
        XCTAssertEqual(LocalDate(2024, 3, 31).adding(months: -1), LocalDate(2024, 2, 29))
        XCTAssertEqual(LocalDate(2026, 11, 30).adding(months: 2), LocalDate(2027, 1, 30))
    }

    func testMonthsBeforeOffset() {
        XCTAssertEqual(Offset.monthsBefore(1).date(before: LocalDate(2026, 12, 5)), LocalDate(2026, 11, 5))
        XCTAssertEqual(Offset.monthsBefore(2).maxDays, 62)
    }

    func testDictatedMonths() {
        let draft = RuleParser.parse("Quand je vois anniversaire, rappelle-moi d'acheter un cadeau deux mois avant")
        XCTAssertEqual(draft.offset, .monthsBefore(2))
        XCTAssertEqual(draft.keywords, ["anniversaire"])
    }
}
