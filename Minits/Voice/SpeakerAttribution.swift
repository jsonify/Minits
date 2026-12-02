import Foundation

// Who said each line, worked out from voiceprints alone. Nothing here touches FluidAudio or the audio, so it's unit
// tested without the models (Tests/MinitsEvalTests/SpeakerAttributionTests.swift); `VoiceEngine` feeds it.

/// A member's voiceprints, passed into the engine.
struct EnrolledVoice: Sendable {
    let id: UUID
    let name: String
    /// Every voiceprint Minits has for them: the voice sample, and what they sounded like in past meetings.
    let embeddings: [[Float]]

    init(id: UUID, name: String, embedding: [Float]) {
        self.init(id: id, name: name, embeddings: [embedding])
    }

    init(id: UUID, name: String, embeddings: [[Float]]) {
        self.id = id
        self.name = name
        self.embeddings = embeddings.filter { !$0.isEmpty }
    }

    /// How alike `vector` is to this person: the closest of their voiceprints.
    func similarity(to vector: [Float]) -> Float {
        embeddings.map { VoiceMath.similarity(vector, $0) }.max() ?? 0
    }
}

/// Tuning knobs for voice matching (cosine similarity of WeSpeaker voiceprints), broken out so the
/// eval CLI can override them without touching `VoiceEngine` itself.
/// Same person usually scores well above 0.5; different people usually below 0.3.
struct VoiceTuning: Sendable {
    var acceptSimilarity: Float = 0.40    // below this, a cluster stays "Guest"
    var sureSimilarity: Float = 0.50      // below this, a voice is flagged for review
    var minimumMargin: Float = 0.06       // best vs runner-up gap; smaller gets flagged
    var overrideGap: Float = 0.10         // a line's best match must clear its cluster's score by this to override it
    /// Two voice clusters this alike are one person the diarizer split in two.
    var sameVoiceSimilarity: Float = 0.55
    /// A line shorter than this has too little voice to judge on its own, so it goes with its cluster.
    var lineEvidenceSeconds: Double = 1.5
    /// An unknown or doubtful voice this much quieter than the meeting's usual speech (as a share of its level) is
    /// probably someone in the background. 0.3 is about 10 dB down.
    var backgroundLoudness: Float = 0.30
    /// An unknown voice's line this short, with this few words, is probably background ("yeah", a laugh, a name).
    var backgroundSeconds: Double = 1.2
    var backgroundWords: Int = 3
}

/// Why a line went to Review, which decides how it's asked about.
enum ReviewKind: String, Codable, Sendable {
    /// This line alone (two members sound alike here, it sounds like someone other than its voice, it was split).
    case line
    /// The whole voice: one answer covers every line from it (an unknown voice, or one Minits isn't sure of).
    case voice
    /// Probably someone who isn't in the meeting: quiet, far off, or a word or two from an unknown voice.
    case background
}

enum VoiceMath {
    /// How alike two voiceprints are (−1…1).
    static func similarity(_ a: [Float], _ b: [Float]) -> Float {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var dot: Float = 0, na: Float = 0, nb: Float = 0
        for i in a.indices {
            dot += a[i] * b[i]
            na += a[i] * a[i]
            nb += b[i] * b[i]
        }
        let denom = (na.squareRoot() * nb.squareRoot())
        return denom > 0 ? dot / denom : 0
    }

    /// Scaled to length 1, so averages weigh every voiceprint by its weight rather than its loudness.
    static func normalized(_ v: [Float]) -> [Float] {
        let length = v.reduce(0) { $0 + $1 * $1 }.squareRoot()
        return length > 0 ? v.map { $0 / length } : v
    }

    /// The weighted average of `vectors` (each normalized first), normalized. Nil if there's nothing to average.
    static func mean(_ vectors: [[Float]], weights: [Double]) -> [Float]? {
        guard let size = vectors.first?.count, size > 0 else { return nil }
        var sum = [Float](repeating: 0, count: size)
        var total: Double = 0
        for (vector, weight) in zip(vectors, weights) where vector.count == size && weight > 0 {
            let unit = normalized(vector)
            for i in 0..<size { sum[i] += unit[i] * Float(weight) }
            total += weight
        }
        guard total > 0 else { return nil }
        return normalized(sum)
    }
}

/// What the engine knows about one stretch of speech, for `SpeakerAttribution`.
struct SegmentEvidence: Sendable {
    /// The diarizer's voice cluster ("S1", "S2"…).
    var cluster: String
    var start: Double
    var end: Double
    var wordCount: Int
    /// The line's own voiceprint; nil when it was too short to take one.
    var embedding: [Float]?
    /// How loud it is (RMS); nil when it couldn't be measured.
    var loudness: Float?

    var duration: Double { end - start }
}

/// Who a line is, and whether and how to ask about it.
struct Attribution: Sendable, Equatable {
    var speakerID: UUID?
    var speakerName: String
    var alternateSpeakerID: UUID?
    var score: Float
    var needsReview: Bool
    var reviewNote: String?
    var reviewKind: ReviewKind?
    /// Lines with the same group are the same voice, so Review can ask about them once.
    var voiceGroup: String
}

/// How a diarizer cluster was matched.
enum ClusterMatch: Equatable, Sendable {
    /// A member, how alike (0…1) and who came second.
    case member(id: UUID, score: Float, runnerUp: UUID?, runnerUpScore: Float)
    /// Nobody on file. Clusters that sound like each other share a guest `key`.
    case guest(key: String)
}

enum SpeakerAttribution {
    static let notOnFile = "Voice isn't on file"
    static let notSure = "Not sure who's speaking"
    static let soundAlike = "Two members sound alike here"
    static let background = "Sounds like background talk"
    static func soundsLike(_ name: String) -> String { "Sounds more like \(name)" }

    // MARK: Clusters

    /// Matches each cluster to a member, or to a guest.
    ///
    /// The best pairs are locked in one-to-one first. The diarizer often splits one person into two clusters over a
    /// long meeting (a different seat, a cold, leaning back), so a cluster left over still goes to a member when it
    /// clearly sounds like them, or sounds like a cluster already given to them. Leftover clusters that sound like
    /// each other become one guest.
    static func matchClusters(
        _ centroids: [String: [Float]], to voices: [EnrolledVoice], tuning: VoiceTuning
    ) -> [String: ClusterMatch] {
        // Sorted so ties don't depend on dictionary order.
        let clusters = centroids.keys.sorted()
        var scores: [String: [(id: UUID, score: Float)]] = [:]
        for cluster in clusters {
            scores[cluster] = voices
                .map { (id: $0.id, score: $0.similarity(to: centroids[cluster]!)) }
                .sorted { $0.score > $1.score }
        }

        var pairs: [(cluster: String, member: UUID, score: Float)] = []
        for cluster in clusters {
            for entry in scores[cluster]! { pairs.append((cluster, entry.id, entry.score)) }
        }
        pairs.sort { $0.score != $1.score ? $0.score > $1.score : $0.cluster < $1.cluster }

        var memberOf: [String: UUID] = [:]
        var primaries: [UUID: [String]] = [:]
        for pair in pairs where pair.score >= tuning.acceptSimilarity {
            guard memberOf[pair.cluster] == nil, primaries[pair.member] == nil else { continue }
            memberOf[pair.cluster] = pair.member
            primaries[pair.member] = [pair.cluster]
        }

        // A second (third…) cluster for someone already matched.
        for cluster in clusters where memberOf[cluster] == nil {
            guard let best = scores[cluster]?.first else { continue }
            let link = (primaries[best.id] ?? [])
                .map { VoiceMath.similarity(centroids[cluster]!, centroids[$0]!) }
                .max() ?? -1
            let sure = best.score >= tuning.sureSimilarity
            let linked = best.score >= tuning.acceptSimilarity && link >= tuning.sameVoiceSimilarity
            let clearlyLinked = link >= tuning.sameVoiceSimilarity + 0.10
            if sure || linked || clearlyLinked {
                memberOf[cluster] = best.id
            }
        }

        var result: [String: ClusterMatch] = [:]
        for (cluster, member) in memberOf {
            let ranked = scores[cluster] ?? []
            let score = ranked.first { $0.id == member }?.score ?? 0
            let runnerUp = ranked.first { $0.id != member }
            result[cluster] = .member(id: member, score: score, runnerUp: runnerUp?.id,
                                      runnerUpScore: runnerUp?.score ?? -1)
        }

        // Guests: join clusters that sound alike, so one person is one guest.
        let guests = clusters.filter { memberOf[$0] == nil }
        var root: [String: String] = Dictionary(uniqueKeysWithValues: guests.map { ($0, $0) })
        func find(_ c: String) -> String {
            var c = c
            while let parent = root[c], parent != c { c = parent }
            return c
        }
        for (i, a) in guests.enumerated() {
            for b in guests[(i + 1)...]
            where VoiceMath.similarity(centroids[a]!, centroids[b]!) >= tuning.sameVoiceSimilarity {
                let ra = find(a), rb = find(b)
                if ra != rb { root[max(ra, rb)] = min(ra, rb) }
            }
        }
        for cluster in guests { result[cluster] = .guest(key: "guest-" + find(cluster)) }
        return result
    }

    // MARK: Lines

    /// Who said each segment, and what to ask about. `segments` in time order.
    static func attribute(
        _ segments: [SegmentEvidence], matches: [String: ClusterMatch], voices: [EnrolledVoice], tuning: VoiceTuning
    ) -> [Attribution] {
        // Guests are numbered in the order they first speak.
        var guestNumbers: [String: Int] = [:]
        for segment in segments {
            if case .guest(let key) = matches[segment.cluster], guestNumbers[key] == nil {
                guestNumbers[key] = guestNumbers.count + 1
            }
        }
        let usual = usualLoudness(segments, matches: matches, tuning: tuning)

        return segments.map { segment in
            let match = matches[segment.cluster] ?? .guest(key: "guest-" + segment.cluster)
            var chosen: UUID?
            var score: Float = 0
            var alternate: UUID?
            var voiceDoubt: String?
            var group: String
            switch match {
            case .member(let id, let clusterScore, let runnerUp, let runnerUpScore):
                chosen = id
                score = clusterScore
                alternate = runnerUp
                group = segment.cluster
                if clusterScore < tuning.sureSimilarity {
                    voiceDoubt = notSure
                } else if runnerUp != nil, clusterScore - runnerUpScore < tuning.minimumMargin {
                    voiceDoubt = soundAlike
                }
            case .guest(let key):
                group = key
                voiceDoubt = notOnFile
            }

            // The line's own voice, when there's enough of it to judge.
            var lineDoubt: String?
            var lineIsSure = false
            if let vector = segment.embedding, segment.duration >= tuning.lineEvidenceSeconds, !voices.isEmpty {
                let ranked = voices.map { ($0, $0.similarity(to: vector)) }.sorted { $0.1 > $1.1 }
                let best = ranked[0]
                let current = ranked.first { $0.0.id == chosen }?.1 ?? -1
                if best.0.id != chosen, best.1 >= tuning.sureSimilarity, best.1 - current > tuning.overrideGap {
                    // This line clearly sounds like someone else.
                    chosen = best.0.id
                    score = best.1
                    lineIsSure = true
                    group = segment.cluster + ">" + best.0.id.uuidString
                } else if best.0.id != chosen, chosen != nil, best.1 >= tuning.acceptSimilarity,
                          best.1 - current >= tuning.minimumMargin {
                    lineDoubt = soundsLike(best.0.name)
                } else if chosen != nil, current >= tuning.sureSimilarity {
                    lineIsSure = true
                    score = max(score, current)
                }
                alternate = ranked.first { $0.0.id != chosen }?.0.id
                if best.0.id != chosen, lineDoubt != nil { alternate = best.0.id }
            }

            let name = chosen.flatMap { id in voices.first { $0.id == id }?.name }
                ?? "Guest \(guestNumbers[group] ?? guestNumbers.count + 1)"
            var line = Attribution(speakerID: chosen, speakerName: name, alternateSpeakerID: alternate,
                                   score: score, needsReview: false, reviewNote: nil, reviewKind: nil,
                                   voiceGroup: group)

            let doubtful = chosen == nil || (voiceDoubt != nil && !lineIsSure)
            if doubtful, isBackground(segment, unknown: chosen == nil, usual: usual, tuning: tuning) {
                line.needsReview = true
                line.reviewNote = background
                line.reviewKind = .background
            } else if let lineDoubt {
                line.needsReview = true
                line.reviewNote = lineDoubt
                line.reviewKind = .line
            } else if doubtful, let voiceDoubt {
                line.needsReview = true
                line.reviewNote = voiceDoubt
                line.reviewKind = .voice
            }
            return line
        }
    }

    /// Quiet compared with the meeting's members, or (for an unknown voice) a word or two.
    static func isBackground(_ segment: SegmentEvidence, unknown: Bool, usual: Float?, tuning: VoiceTuning) -> Bool {
        if let usual, usual > 0, let loudness = segment.loudness, loudness < usual * tuning.backgroundLoudness {
            return true
        }
        return unknown && segment.duration < tuning.backgroundSeconds && segment.wordCount <= tuning.backgroundWords
    }

    /// How loud the members usually are: the median level of lines from clusters matched for sure (or of every line,
    /// if none are).
    static func usualLoudness(
        _ segments: [SegmentEvidence], matches: [String: ClusterMatch], tuning: VoiceTuning
    ) -> Float? {
        func median(_ values: [Float]) -> Float? {
            guard !values.isEmpty else { return nil }
            let sorted = values.sorted()
            return sorted[sorted.count / 2]
        }
        let members = segments.filter {
            if case .member(_, let score, _, _) = matches[$0.cluster] { return score >= tuning.sureSimilarity }
            return false
        }
        return median(members.compactMap(\.loudness)) ?? median(segments.compactMap(\.loudness))
    }
}
