@testable import Minits
import SwiftData
import XCTest

/// What Review does to a meeting: one question per voice, the background pile, deleting lines, and learning each
/// member's voice once everything's checked. In the app-hosted target because it's the one CI runs with the models.
@MainActor
final class ReviewActionsTests: XCTestCase {
    private var container: ModelContainer?

    private func makeContext() throws -> ModelContext {
        let container = try ScreenFixtures.emptyContainer()
        self.container = container
        return ModelContext(container)
    }

    private func line(_ start: Double, _ seconds: Double = 3, _ text: String = "Something said", speaker: Member? = nil,
                      guest: String = "Guest 1", kind: ReviewKind? = nil, group: String? = nil,
                      voiceprint: [Float]? = nil) -> TranscriptLine {
        let line = TranscriptLine(start: start, end: start + seconds, text: text)
        line.speakerID = speaker?.id
        line.speakerName = speaker?.name ?? guest
        line.needsReview = kind != nil
        line.reviewNote = kind.map { _ in "Check" }
        line.reviewKindRaw = kind?.rawValue
        line.voiceGroup = group
        line.embedding = voiceprint
        return line
    }

    private func unit(_ i: Int, size: Int = 8) -> [Float] {
        var v = [Float](repeating: 0, count: size)
        v[i] = 1
        return v
    }

    func testReviewAsksOncePerVoiceAndOnceForTheBackground() throws {
        let context = try makeContext()
        let maria = Member(name: "Maria", role: "")
        context.insert(maria)
        let meeting = Meeting(title: "Board", attendeeIDs: [maria.id])
        context.insert(meeting)
        meeting.lines = [
            line(0, speaker: maria),
            line(5, kind: .voice, group: "guest-S2"),
            line(10, kind: .voice, group: "guest-S2"),
            line(15, kind: .voice, group: "guest-S2"),
            line(20, kind: .background, group: "guest-S3"),
            line(25, kind: .background, group: "guest-S4"),
            line(30, speaker: maria, kind: .line, group: "S1"),
            line(35, speaker: maria, kind: .voice, group: "S1"),
        ]
        meeting.updateReviewStatus()

        let items = meeting.reviewItems
        XCTAssertEqual(items.background.count, 2)
        XCTAssertEqual(items.voices.map(\.id), ["guest-S2", "S1"])
        XCTAssertEqual(items.voices[0].lines.count, 3)
        XCTAssertEqual(items.lines.count, 1)
        XCTAssertEqual(meeting.reviewItemCount, 4, "background, two voices, one line")
        XCTAssertEqual(meeting.linesNeedingReview.count, 7)
        XCTAssertEqual(meeting.linesForWriteUp.count, 6, "unkept background is left out of the write-up")
    }

    func testOlderLinesAreStillAskedAboutOneAtATime() throws {
        let context = try makeContext()
        let meeting = Meeting(title: "Old", attendeeIDs: [])
        context.insert(meeting)
        let old = line(0)
        old.needsReview = true
        old.reviewNote = "Voice isn't on file"
        meeting.lines = [old, line(5, kind: .voice)]  // a voice line with no group, too
        XCTAssertEqual(meeting.reviewItems.lines.count, 2)
        XCTAssertEqual(meeting.reviewItemCount, 2)
    }

    func testAnsweringForAVoiceAnswersEveryLine() throws {
        let context = try makeContext()
        let dev = Member(name: "Dev", role: "")
        context.insert(dev)
        let meeting = Meeting(title: "Board", attendeeIDs: [dev.id])
        context.insert(meeting)
        let lines = (0..<3).map { line(Double($0) * 5, kind: .voice, group: "guest-S2") }
        meeting.lines = lines + [line(20, kind: .line)]

        meeting.assign(meeting.linesInVoice(of: lines[1]), to: dev)

        XCTAssertTrue(lines.allSatisfy { $0.speakerID == dev.id && $0.speakerName == "Dev" && !$0.needsReview })
        XCTAssertTrue(lines.allSatisfy { $0.reviewKindRaw == nil })
        XCTAssertEqual(meeting.reviewItemCount, 1)
        XCTAssertEqual(meeting.status, .needsReview)
    }

    func testDeletingAVoiceTakesOnlyItsLines() throws {
        let context = try makeContext()
        let meeting = Meeting(title: "Café", kind: .adHoc, attendeeIDs: [])
        context.insert(meeting)
        let keep = line(0, guest: "Guest 1", kind: .voice, group: "guest-S1")
        let doomed = (1...3).map { line(Double($0) * 5, guest: "Guest 2", kind: .voice, group: "guest-S2") }
        meeting.lines = [keep] + doomed
        try context.save()

        meeting.delete(meeting.linesInVoice(of: doomed[0]), in: context)
        try context.save()

        XCTAssertEqual(meeting.sortedLines.map(\.id), [keep.id])
        XCTAssertEqual(try context.fetch(FetchDescriptor<TranscriptLine>()).count, 1)
        XCTAssertEqual(meeting.status, .needsReview)

        meeting.delete([keep], in: context)
        XCTAssertEqual(meeting.status, .ready)
        XCTAssertTrue(meeting.lines.isEmpty)
    }

    func testAnOlderGuestIsOneVoiceByName() throws {
        let context = try makeContext()
        let meeting = Meeting(title: "Old", attendeeIDs: [])
        context.insert(meeting)
        meeting.lines = [line(0, guest: "Guest 1"), line(5, guest: "Guest 2"), line(10, guest: "Guest 1")]
        XCTAssertEqual(meeting.linesInVoice(of: meeting.sortedLines[0]).map(\.start), [0, 10])
    }

    func testKeepingBackgroundLinesKeepsThemInTheWriteUp() throws {
        let context = try makeContext()
        let meeting = Meeting(title: "Board", attendeeIDs: [])
        context.insert(meeting)
        let bg = [line(0, kind: .background), line(5, kind: .background)]
        meeting.lines = bg
        meeting.keep(bg)
        XCTAssertEqual(meeting.linesForWriteUp.count, 2)
        XCTAssertEqual(meeting.status, .ready)
    }

    // MARK: Learning

    func testACheckedMeetingTeachesEachMemberTheirVoiceOnce() throws {
        let context = try makeContext()
        let maria = Member(name: "Maria", role: "")
        maria.saveVoice(unit(0))
        let jo = Member(name: "Jo", role: "")  // no voice: nothing to learn into
        context.insert(maria)
        context.insert(jo)
        let meeting = Meeting(title: "Board", attendeeIDs: [maria.id, jo.id])
        context.insert(meeting)
        // At the table Maria sounds partly like her sample, partly like axis 1.
        let atTable = VoiceMath.normalized([0.6, 0.8, 0, 0, 0, 0, 0, 0])
        meeting.lines = (0..<8).map { line(Double($0) * 5, 4, speaker: maria, voiceprint: atTable) }
            + [line(50, 4, speaker: jo, voiceprint: unit(3))]
        meeting.updateReviewStatus()

        XCTAssertEqual(meeting.learnVoices(from: [maria, jo]).map(\.name), ["Maria"])
        let learned = try XCTUnwrap(maria.meetingEmbedding)
        XCTAssertEqual(VoiceMath.similarity(learned, atTable), 1, accuracy: 1e-5)
        XCTAssertEqual(maria.meetingVoiceSeconds, 32)
        XCTAssertEqual(maria.voiceprints.count, 2)
        XCTAssertNil(jo.meetingEmbedding)
        XCTAssertTrue(meeting.learnVoices(from: [maria, jo]).isEmpty, "once per meeting")
    }

    func testNothingIsLearnedWhileLinesNeedACheck() throws {
        let context = try makeContext()
        let maria = Member(name: "Maria", role: "")
        maria.saveVoice(unit(0))
        context.insert(maria)
        let meeting = Meeting(title: "Board", attendeeIDs: [maria.id])
        context.insert(meeting)
        meeting.lines = (0..<8).map { line(Double($0) * 5, 4, speaker: maria, voiceprint: unit(0)) }
            + [line(50, kind: .voice, group: "guest-S2")]
        meeting.updateReviewStatus()

        XCTAssertTrue(meeting.learnVoices(from: [maria]).isEmpty)
        XCTAssertFalse(meeting.learnedVoices)
    }

    func testTooLittleOrUnlikeSpeechTeachesNothing() throws {
        let context = try makeContext()
        let maria = Member(name: "Maria", role: "")
        maria.saveVoice(unit(0))
        context.insert(maria)
        let meeting = Meeting(title: "Board", attendeeIDs: [maria.id])
        context.insert(meeting)
        meeting.lines = (0..<3).map { line(Double($0) * 5, 4, speaker: maria, voiceprint: unit(0)) }  // 12 s
            + (0..<10).map { line(100 + Double($0) * 5, 4, speaker: maria, voiceprint: unit(2)) }  // not like her
        meeting.updateReviewStatus()

        XCTAssertTrue(meeting.learnVoices(from: [maria]).isEmpty)
        XCTAssertNil(maria.meetingEmbedding)
    }

    func testANewVoiceSampleOrForgettingStartsLearningOver() throws {
        let context = try makeContext()
        let maria = Member(name: "Maria", role: "")
        context.insert(maria)
        maria.saveVoice(unit(0))
        maria.learn(unit(1), seconds: 30)
        XCTAssertNotNil(maria.meetingEmbedding)

        maria.saveVoice(unit(2))
        XCTAssertNil(maria.meetingEmbedding)
        XCTAssertEqual(maria.meetingVoiceSeconds, 0)
        XCTAssertEqual(maria.voiceprints, [unit(2)])

        maria.learn(unit(1), seconds: 30)
        maria.forgetVoice(in: context)
        XCTAssertNil(maria.meetingEmbedding)
        XCTAssertTrue(maria.voiceprints.isEmpty)
    }

    func testLaterMeetingsBlendIn() throws {
        let context = try makeContext()
        let maria = Member(name: "Maria", role: "")
        context.insert(maria)
        maria.learn(unit(0), seconds: 60)
        maria.learn(unit(1), seconds: 60)
        let blended = try XCTUnwrap(maria.meetingEmbedding)
        XCTAssertEqual(blended[0], blended[1], accuracy: 1e-5, "two meetings of the same length weigh the same")
    }

    func testSplittingALineDropsItsMixedVoiceprint() throws {
        let context = try makeContext()
        let meeting = Meeting(title: "Board", attendeeIDs: [])
        context.insert(meeting)
        let whole = line(0, 4, "anything there? Oh, yeah", group: "S1", voiceprint: unit(0))
        meeting.lines = [whole]
        let second = try XCTUnwrap(meeting.split(whole, atWord: 2))
        XCTAssertNil(whole.voiceprint)
        XCTAssertNil(second.voiceprint)
        XCTAssertEqual(second.voiceGroup, "S1")
        XCTAssertEqual(meeting.reviewItems.lines.count, 2, "split halves are asked about one at a time")
    }
}
