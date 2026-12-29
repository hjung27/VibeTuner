import XCTest
@testable import VibeTuner

final class TuningTests: XCTestCase {
    func testStandardGuitarUsesStringTargetsInCents() {
        let lowE = TunerData(pitch: 81.9, mode: .guitar).closestNote
        XCTAssertEqual(lowE.note, .E)
        XCTAssertEqual(lowE.octave, 2)
        XCTAssertTrue(lowE.distance.isFlat)

        let highE = TunerData(pitch: 330.9, mode: .guitar).closestNote
        XCTAssertEqual(highE.note, .E)
        XCTAssertEqual(highE.octave, 4)
        XCTAssertTrue(highE.distance.isSharp)
    }

    func testChromaticCanMatchNotesBetweenGuitarStrings() {
        XCTAssertEqual(TunerData(pitch: 130.81).closestNote.note, .C)
        XCTAssertEqual(TunerData(pitch: 130.81, mode: .guitar).closestNote.note, .D)
    }
}
