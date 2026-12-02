import XCTest

/// Who said each line, from voiceprints alone (`SpeakerAttribution`): many clusters for one person, one question per
/// voice, and background talk set aside. The voiceprints here are made-up vectors whose likeness to each member is
/// exact: members sit on their own axes, and every vector fills the rest of its length on a "noise" axis of its own.
final class SpeakerAttributionTests: XCTestCase {
    private let maria = EnrolledVoice(id: UUID(), name: "Maria", embedding: axis(0))
    private let dev = EnrolledVoice(id: UUID(), name: "Dev", embedding: axis(1))
    private let tuning = VoiceTuning()
    private var voices: [EnrolledVoice] { [maria, dev] }

    private static let size = 32

    private static func axis(_ i: Int) -> [Float] {
        var v = [Float](repeating: 0, count: size)
        v[i] = 1
        return v
    }

    /// A unit vector this alike to each axis in `parts`, the rest on axis `noise`.
    private static func vec(_ parts: [Int: Float], noise: Int) -> [Float] {
        var v = [Float](repeating: 0, count: size)
        var used: Float = 0
        for (i, x) in parts {
            v[i] = x
            used += x * x
        }
        v[noise] = max(0, 1 - used).squareRoot()
        return v
    }

    private func vec(_ parts: [Int: Float], noise: Int) -> [Float] { Self.vec(parts, noise: noise) }

    private func segment(_ cluster: String, at start: Double = 0, seconds: Double = 3, words: Int = 8,
                         embedding: [Float]? = nil, loudness: Float? = 0.1) -> SegmentEvidence {
        SegmentEvidence(cluster: cluster, start: start, end: start + seconds, wordCount: words,
                        embedding: embedding, loudness: loudness)
    }

    // MARK: Clusters

    func testASecondClusterThatClearlySoundsLikeAMemberIsThem() {
        let matches = SpeakerAttribution.matchClusters([
            "S1": vec([0: 0.8], noise: 5),
            "S2": vec([1: 0.8], noise: 6),
            "S3": vec([0: 0.55], noise: 7),
        ], to: voices, tuning: tuning)

        guard case .member(let id, _, _, _) = matches["S3"] else { return XCTFail("S3 should be Maria, not a guest") }
        XCTAssertEqual(id, maria.id)
    }

    func testASecondClusterLikeTheFirstOneIsTheSamePerson() {
        // Only a fair match to Maria's sample, but it sounds just like the cluster that's already hers.
        let matches = SpeakerAttribution.matchClusters([
            "S1": vec([0: 0.8], noise: 5),
            "S3": vec([0: 0.45], noise: 5),
        ], to: voices, tuning: tuning)

        guard case .member(let id, _, _, _) = matches["S3"] else { return XCTFail("S3 should be Maria") }
        XCTAssertEqual(id, maria.id)
    }

    func testAFairMatchThatSoundsUnlikeTheirClusterStaysAGuest() {
        let matches = SpeakerAttribution.matchClusters([
            "S1": vec([0: 0.8], noise: 5),
            "S3": vec([0: 0.45], noise: 6),
        ], to: voices, tuning: tuning)

        guard case .guest = matches["S3"] else { return XCTFail("S3 should be a guest") }
    }

    func testGuestsWhoSoundAlikeAreOneGuest() {
        let matches = SpeakerAttribution.matchClusters([
            "G1": vec([:], noise: 7),
            "G2": vec([7: 0.8], noise: 8),
            "G3": vec([:], noise: 9),
        ], to: voices, tuning: tuning)

        XCTAssertEqual(matches["G1"], matches["G2"])
        XCTAssertNotEqual(matches["G1"], matches["G3"])

        let lines = SpeakerAttribution.attribute(
            [segment("G3", at: 0), segment("G1", at: 5), segment("G2", at: 10)],
            matches: matches, voices: voices, tuning: tuning)
        XCTAssertEqual(lines.map(\.speakerName), ["Guest 1", "Guest 2", "Guest 2"])
        XCTAssertEqual(lines[1].voiceGroup, lines[2].voiceGroup)
    }

    func testAMemberMatchesTheirBestVoiceprint() {
        // A voice sample from across the room is a poor match; what Minits learned at the table is a good one.
        let learned = EnrolledVoice(id: maria.id, name: "Maria", embeddings: [Self.axis(0), Self.axis(3)])
        XCTAssertEqual(learned.similarity(to: vec([3: 0.7], noise: 9)), 0.7, accuracy: 1e-5)
        XCTAssertEqual(maria.similarity(to: vec([3: 0.7], noise: 9)), 0, accuracy: 1e-5)
    }

    // MARK: Lines

    private var sureMatches: [String: ClusterMatch] {
        SpeakerAttribution.matchClusters(["S1": vec([0: 0.8], noise: 5), "S2": vec([1: 0.8], noise: 6)],
                                         to: voices, tuning: tuning)
    }

    func testAShortLineGoesWithItsCluster() {
        // A second of voice is too little to judge, even if it leans towards Dev.
        let lines = SpeakerAttribution.attribute(
            [segment("S1", seconds: 1.0, embedding: vec([1: 0.6], noise: 9))],
            matches: sureMatches, voices: voices, tuning: tuning)
        XCTAssertEqual(lines[0].speakerID, maria.id)
        XCTAssertFalse(lines[0].needsReview)
    }

    func testALongLineThatClearlySoundsLikeSomeoneElseIsThem() {
        let lines = SpeakerAttribution.attribute(
            [segment("S1", embedding: vec([1: 0.8], noise: 9))],
            matches: sureMatches, voices: voices, tuning: tuning)
        XCTAssertEqual(lines[0].speakerID, dev.id)
        XCTAssertFalse(lines[0].needsReview)
    }

    func testALongLineLeaningToSomeoneElseIsAskedAboutAlone() {
        let lines = SpeakerAttribution.attribute(
            [segment("S1", embedding: vec([0: 0.35, 1: 0.45], noise: 9))],
            matches: sureMatches, voices: voices, tuning: tuning)
        XCTAssertEqual(lines[0].speakerID, maria.id)
        XCTAssertTrue(lines[0].needsReview)
        XCTAssertEqual(lines[0].reviewKind, .line)
        XCTAssertEqual(lines[0].reviewNote, "Sounds more like Dev")
        XCTAssertEqual(lines[0].alternateSpeakerID, dev.id)
    }

    func testASureVoiceIsNotAskedAbout() {
        let lines = SpeakerAttribution.attribute(
            (0..<20).map { segment("S1", at: Double($0) * 4, embedding: vec([0: 0.7], noise: 9)) },
            matches: sureMatches, voices: voices, tuning: tuning)
        XCTAssertTrue(lines.allSatisfy { !$0.needsReview })
    }

    func testAnUnsureVoiceIsAskedAboutAsOneVoice() {
        let matches = SpeakerAttribution.matchClusters(["S1": vec([0: 0.45], noise: 5)], to: voices, tuning: tuning)
        let lines = SpeakerAttribution.attribute(
            [segment("S1", at: 0, seconds: 1), segment("S1", at: 5, seconds: 1),
             segment("S1", at: 10, embedding: vec([0: 0.7], noise: 9))],
            matches: matches, voices: voices, tuning: tuning)

        XCTAssertEqual(lines.map(\.speakerID), [maria.id, maria.id, maria.id])
        XCTAssertEqual(lines[0].reviewKind, .voice)
        XCTAssertEqual(lines[0].reviewNote, SpeakerAttribution.notSure)
        XCTAssertEqual(lines[0].voiceGroup, lines[1].voiceGroup)
        XCTAssertFalse(lines[2].needsReview, "a line that sounds just like her on its own needs no check")
    }

    func testAnUnknownVoiceIsAskedAboutAsOneVoice() {
        let matches = SpeakerAttribution.matchClusters(
            ["S1": vec([0: 0.8], noise: 5), "G1": vec([:], noise: 7)], to: voices, tuning: tuning)
        let lines = SpeakerAttribution.attribute(
            [segment("S1", at: 0), segment("G1", at: 5), segment("G1", at: 10)],
            matches: matches, voices: voices, tuning: tuning)

        XCTAssertNil(lines[1].speakerID)
        XCTAssertEqual(lines[1].speakerName, "Guest 1")
        XCTAssertEqual(lines[1].reviewKind, .voice)
        XCTAssertEqual(lines[1].reviewNote, SpeakerAttribution.notOnFile)
        XCTAssertEqual(lines[1].voiceGroup, lines[2].voiceGroup)
    }

    // MARK: Background

    func testAQuietUnknownVoiceIsBackground() {
        let matches = SpeakerAttribution.matchClusters(
            ["S1": vec([0: 0.8], noise: 5), "G1": vec([:], noise: 7)], to: voices, tuning: tuning)
        let lines = SpeakerAttribution.attribute(
            [segment("S1", at: 0, loudness: 0.1), segment("S1", at: 4, loudness: 0.12),
             segment("G1", at: 8, loudness: 0.02), segment("G1", at: 12, loudness: 0.09)],
            matches: matches, voices: voices, tuning: tuning)

        XCTAssertEqual(lines[2].reviewKind, .background)
        XCTAssertEqual(lines[2].reviewNote, SpeakerAttribution.background)
        XCTAssertEqual(lines[3].reviewKind, .voice, "as loud as the table: someone to name, not background")
    }

    func testAWordOrTwoFromAnUnknownVoiceIsBackground() {
        let matches = SpeakerAttribution.matchClusters(["G1": vec([:], noise: 7)], to: voices, tuning: tuning)
        let lines = SpeakerAttribution.attribute(
            [segment("G1", seconds: 0.8, words: 1)], matches: matches, voices: voices, tuning: tuning)
        XCTAssertEqual(lines[0].reviewKind, .background)
    }

    func testAQuietMemberWhoIsSureIsNotBackground() {
        let lines = SpeakerAttribution.attribute(
            [segment("S1", at: 0, loudness: 0.1), segment("S2", at: 4, loudness: 0.1),
             segment("S1", at: 8, seconds: 0.8, words: 1, loudness: 0.01)],
            matches: sureMatches, voices: voices, tuning: tuning)
        XCTAssertFalse(lines[2].needsReview)
    }

    func testNoLoudnessMeansNoQuietTest() {
        let matches = SpeakerAttribution.matchClusters(["G1": vec([:], noise: 7)], to: voices, tuning: tuning)
        let lines = SpeakerAttribution.attribute(
            [segment("G1", loudness: nil)], matches: matches, voices: voices, tuning: tuning)
        XCTAssertEqual(lines[0].reviewKind, .voice)
    }

    // MARK: Maths

    func testMeanWeighsByWeightAndIsUnitLength() throws {
        let mean = try XCTUnwrap(VoiceMath.mean([Self.axis(0), Self.axis(1).map { $0 * 5 }], weights: [3, 1]))
        XCTAssertEqual(mean[0] / mean[1], 3, accuracy: 1e-5, "loudness doesn't count, weight does")
        XCTAssertEqual(mean.reduce(0) { $0 + $1 * $1 }, 1, accuracy: 1e-5)
        XCTAssertNil(VoiceMath.mean([], weights: []))
    }
}
