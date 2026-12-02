import XCTest

/// `VoiceEngine.mergeShortTurns`: back-to-back pieces from one person join, and so do flagged pieces Review asks about
/// as one voice; lines asked about one at a time stay apart.
final class MergeTurnsTests: XCTestCase {
    private func line(_ start: Double, _ end: Double, _ name: String, kind: ReviewKind? = nil, group: String? = nil,
                      voiceprint: [Float]? = nil) -> ProcessedLine {
        ProcessedLine(start: start, end: end, text: "x", speakerID: nil, speakerName: name, alternateSpeakerID: nil,
                      confidence: 0.5, needsReview: kind != nil, reviewNote: kind.map { $0.rawValue },
                      wordStarts: [start], reviewKind: kind, voiceGroup: group, voiceprint: voiceprint)
    }

    func testUnflaggedTurnsJoinAndAverageTheirVoiceprints() throws {
        let merged = VoiceEngine.mergeShortTurns([
            line(0, 3, "Maria", group: "S1", voiceprint: [1, 0]),
            line(3.5, 4.5, "Maria", group: "S1", voiceprint: [0, 1]),
        ])
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].end, 4.5)
        let print = try XCTUnwrap(merged[0].voiceprint)
        XCTAssertEqual(print[0] / print[1], 3, accuracy: 1e-5, "weighted by how long each piece is")
    }

    func testOneVoicesFlaggedTurnsJoin() {
        let merged = VoiceEngine.mergeShortTurns([
            line(0, 2, "Guest 1", kind: .voice, group: "guest-S2"),
            line(2.5, 4, "Guest 1", kind: .voice, group: "guest-S2"),
        ])
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].reviewKind, .voice)
    }

    func testLinesAskedAboutAloneStayApart() {
        let merged = VoiceEngine.mergeShortTurns([
            line(0, 2, "Maria", kind: .line, group: "S1"),
            line(2.5, 4, "Maria", kind: .line, group: "S1"),
            line(4.5, 6, "Maria"),
        ])
        XCTAssertEqual(merged.count, 3)
    }

    func testDifferentVoicesOrKindsStayApart() {
        let merged = VoiceEngine.mergeShortTurns([
            line(0, 2, "Guest 1", kind: .voice, group: "guest-S2"),
            line(2.5, 4, "Guest 1", kind: .voice, group: "guest-S3"),
            line(4.5, 6, "Guest 1", kind: .background, group: "guest-S3"),
        ])
        XCTAssertEqual(merged.count, 3)
    }
}
