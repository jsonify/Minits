import XCTest

final class VoiceTuningTests: XCTestCase {
    func testDefaultsMatchTodaysConstants() {
        let tuning = VoiceTuning()
        XCTAssertEqual(tuning.acceptSimilarity, 0.40)
        XCTAssertEqual(tuning.sureSimilarity, 0.50)
        XCTAssertEqual(tuning.minimumMargin, 0.06)
        XCTAssertEqual(tuning.overrideGap, 0.10)
        XCTAssertEqual(tuning.sameVoiceSimilarity, 0.55)
        XCTAssertEqual(tuning.lineEvidenceSeconds, 1.5)
        XCTAssertEqual(tuning.backgroundLoudness, 0.30)
        XCTAssertEqual(tuning.backgroundSeconds, 1.2)
        XCTAssertEqual(tuning.backgroundWords, 3)
    }
}
