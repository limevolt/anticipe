import XCTest
@testable import AnticipeEngine

final class PlaceCodeTests: XCTestCase {
    private let parser = ShiftParser(remotePrefixes: ["FAR"])

    func testWorkplaceCodeBeforeHoursIsAShift() {
        let shift = parser.parse("MLE 10-18")
        XCTAssertEqual(shift?.startTime, TimeOfDay(10))
        XCTAssertEqual(shift?.endTime, TimeOfDay(18))
        XCTAssertEqual(shift?.isRemote, false)
        XCTAssertEqual(parser.parse("WAR 18-8")?.isNight, true)
    }

    func testListedPrefixStaysRemote() {
        XCTAssertEqual(parser.parse("FAR 18-8")?.isRemote, true)
    }

    func testOrdinaryWordsAreNotPlaceCodes() {
        XCTAssertNil(parser.parse("Foot 10-12"))
        XCTAssertNil(parser.parse("Cinema 18-20"))
        XCTAssertNil(parser.parse("18-8 MLE"))
        XCTAssertNil(parser.parse("AB CD 10-18"))
    }
}
