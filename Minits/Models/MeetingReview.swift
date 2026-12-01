import Foundation
import SwiftData

// What Review does to a meeting's lines: ask about a voice once, set aside background talk, delete lines that
// aren't part of the meeting, and once everything's checked, learn how each member sounded.

extension TranscriptLine {
    /// How Review asks about it. Lines from before voice groups existed are asked about one at a time.
    var reviewKind: ReviewKind {
        get { reviewKindRaw.flatMap(ReviewKind.init(rawValue:)) ?? .line }
        set { reviewKindRaw = newValue.rawValue }
    }

    var embedding: [Float]? {
        get { voiceprint.map(Data.toFloats) }
        set { voiceprint = newValue.map(Data.fromFloats) }
    }

    /// No longer needs a check.
    func markChecked() {
        needsReview = false
        reviewNote = nil
        reviewKindRaw = nil
    }

    var duration: Double { max(0, end - start) }
}

/// Lines Review asks about together: every flagged line from one voice.
struct VoiceGroup: Identifiable {
    let id: String
    /// In time order.
    let lines: [TranscriptLine]

    /// The line to play and show: the longest, so there's the most voice to go on.
    var sample: TranscriptLine { lines.max { $0.duration < $1.duration } ?? lines[0] }
    var speakerID: UUID? { lines.first?.speakerID }
    var speakerName: String { lines.first?.speakerName ?? "" }
    var alternateSpeakerID: UUID? { sample.alternateSpeakerID ?? lines.lazy.compactMap(\.alternateSpeakerID).first }
    var reviewNote: String { lines.first?.reviewNote ?? SpeakerAttribution.notSure }
    var seconds: Double { lines.reduce(0) { $0 + $1.duration } }
}

/// What's left to check, as Review shows it.
struct ReviewItems {
    /// Probably not part of the meeting, cleared in one go.
    var background: [TranscriptLine] = []
    /// Voices asked about once each.
    var voices: [VoiceGroup] = []
    /// Lines asked about one at a time.
    var lines: [TranscriptLine] = []

    /// How many answers Review needs: the background pile counts as one, a voice as one, each other line as one.
    var count: Int { (background.isEmpty ? 0 : 1) + voices.count + lines.count }
}

extension Meeting {
    var reviewItems: ReviewItems {
        var items = ReviewItems()
        var groups: [String: [TranscriptLine]] = [:]
        var order: [String] = []
        for line in linesNeedingReview {
            switch line.reviewKind {
            case .background:
                items.background.append(line)
            case .voice:
                guard let group = line.voiceGroup else {
                    items.lines.append(line)
                    continue
                }
                if groups[group] == nil { order.append(group) }
                groups[group, default: []].append(line)
            case .line:
                items.lines.append(line)
            }
        }
        items.voices = order.map { VoiceGroup(id: $0, lines: groups[$0]!) }
        return items
    }

    /// How many answers Review still needs (see `ReviewItems.count`).
    var reviewItemCount: Int { reviewItems.count }

    /// The lines the write-up uses: everything but lines set aside as background that nobody has kept yet.
    var linesForWriteUp: [TranscriptLine] {
        sortedLines.filter { !($0.needsReview && $0.reviewKind == .background) }
    }

    /// Every line from `line`'s voice that still needs a check: its voice group's flagged lines, or for an older
    /// meeting's guest, every line under that guest's name. Just `line` otherwise.
    func linesInVoice(of line: TranscriptLine) -> [TranscriptLine] {
        if let group = line.voiceGroup, line.needsReview, line.reviewKind == .voice {
            return sortedLines.filter { $0.needsReview && $0.reviewKind == .voice && $0.voiceGroup == group }
        }
        if line.speakerID == nil {
            return sortedLines.filter { $0.speakerID == nil && $0.speakerName == line.speakerName }
        }
        return [line]
    }

    /// Gives every line in `lines` to `member` and marks them checked.
    func assign(_ lines: [TranscriptLine], to member: Member) {
        for line in lines {
            line.speakerID = member.id
            line.speakerName = member.name
            line.markChecked()
        }
        updateReviewStatus()
    }

    /// Keeps `lines` as they are (who Minits thought said them) and marks them checked.
    func keep(_ lines: [TranscriptLine]) {
        for line in lines { line.markChecked() }
        updateReviewStatus()
    }

    /// Takes `lines` out of the transcript for good. The recording isn't touched. Save the context afterwards.
    func delete(_ doomed: [TranscriptLine], in context: ModelContext) {
        let ids = Set(doomed.map(\.id))
        lines.removeAll { ids.contains($0.id) }
        for line in doomed { context.delete(line) }
        updateReviewStatus()
    }

    /// Ready once nothing needs a check.
    func updateReviewStatus() {
        status = linesNeedingReview.isEmpty ? .ready : .needsReview
    }
}

// MARK: Learning voices

enum VoiceLearning {
    /// Lines shorter than this carry too little voice to learn from.
    static let minimumLineSeconds: Double = 2
    /// A member needs at least this much checked speech in a meeting before Minits learns from it.
    static let minimumSeconds: Double = 20
    /// A line that sounds less like the member than this is left out, in case it was attributed by mistake.
    static let minimumSimilarity: Float = 0.25
    /// The most a member's past meetings weigh against a new one, so recent meetings keep counting.
    static let memorySeconds: Double = 600
}

extension Member {
    /// Blends what they sounded like in a meeting (`embedding`, from `seconds` of speech) into what Minits has learned.
    func learn(_ embedding: [Float], seconds: Double) {
        guard seconds > 0 else { return }
        if let old = meetingEmbedding, old.count == embedding.count {
            let weight = min(meetingVoiceSeconds, VoiceLearning.memorySeconds)
            meetingEmbedding = VoiceMath.mean([old, embedding], weights: [weight, seconds]) ?? embedding
        } else {
            meetingEmbedding = VoiceMath.normalized(embedding)
        }
        meetingVoiceSeconds = min(meetingVoiceSeconds + seconds, VoiceLearning.memorySeconds * 10)
    }
}

extension Meeting {
    /// Once every line is checked, learns how each member with a voice sounded in this meeting, so the next one
    /// matches them better. Happens once per meeting; returns the members it learned from. Save the context afterwards.
    @discardableResult
    func learnVoices(from members: [Member]) -> [Member] {
        guard !learnedVoices, status == .ready, linesNeedingReview.isEmpty else { return [] }
        learnedVoices = true
        var learned: [Member] = []
        for member in members where member.hasVoice {
            let known = member.voiceprints
            var vectors: [[Float]] = []
            var weights: [Double] = []
            for line in lines where line.speakerID == member.id && line.duration >= VoiceLearning.minimumLineSeconds {
                guard let vector = line.embedding else { continue }
                let likeness = known.map { VoiceMath.similarity(vector, $0) }.max() ?? 0
                guard likeness >= VoiceLearning.minimumSimilarity else { continue }
                vectors.append(vector)
                weights.append(line.duration)
            }
            let seconds = weights.reduce(0, +)
            guard seconds >= VoiceLearning.minimumSeconds,
                  let average = VoiceMath.mean(vectors, weights: weights) else { continue }
            member.learn(average, seconds: seconds)
            learned.append(member)
        }
        return learned
    }
}
