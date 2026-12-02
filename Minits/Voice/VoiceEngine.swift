import AVFoundation
import FluidAudio
import Foundation

/// One line of the finished transcript, before it's saved.
struct ProcessedLine: Sendable {
    var start: Double
    var end: Double
    var text: String
    var speakerID: UUID?
    var speakerName: String
    var alternateSpeakerID: UUID?
    var confidence: Double
    var needsReview: Bool
    var reviewNote: String?
    /// When each word of `text` starts, in seconds.
    var wordStarts: [Double] = []
    /// How Review asks about it (nil when it doesn't need a check).
    var reviewKind: ReviewKind?
    /// Lines from the same voice share a group, so Review can ask about them once.
    var voiceGroup: String?
    /// The line's own voiceprint, kept so a checked meeting can teach Minits how each member sounds.
    var voiceprint: [Float]?
}

enum ProcessingStage: Sendable, Equatable {
    case preparingModels
    case findingSpeakers(Double)
    case matchingVoices
    /// How far through the recording transcription has got, from the windows FluidAudio has finished.
    case transcribing(Double)
    case assembling

    var label: String {
        switch self {
        case .preparingModels: return "Getting the voice models ready"
        case .findingSpeakers: return "Finding where each voice speaks"
        case .matchingVoices: return "Matching voices to members"
        case .transcribing: return "Writing the transcript"
        case .assembling: return "Putting it together"
        }
    }

    /// Which step this is, of `ProcessingStage.stepCount`.
    var step: Int {
        switch self {
        case .preparingModels: return 1
        case .findingSpeakers: return 2
        case .matchingVoices: return 3
        case .transcribing: return 4
        case .assembling: return 5
        }
    }

    static let stepCount = 5

    /// How far the whole job is. Transcription takes the most time, so it gets the biggest share.
    var fraction: Double {
        switch self {
        case .preparingModels: return 0.03
        case .findingSpeakers(let p): return 0.05 + 0.40 * Self.clamped(p)
        case .matchingVoices: return 0.45
        case .transcribing(let p): return 0.50 + 0.45 * Self.clamped(p)
        case .assembling: return 0.95
        }
    }

    /// Where this step ends: the readout creeps toward it between real updates, so a step that reports nothing
    /// (loading models, matching, a single-window transcript) still visibly moves.
    var ceiling: Double {
        switch self {
        case .preparingModels: return 0.05
        case .findingSpeakers: return 0.45
        case .matchingVoices: return 0.50
        case .transcribing: return 0.95
        case .assembling: return 0.99
        }
    }

    private static func clamped(_ p: Double) -> Double { min(max(p, 0), 1) }
}

/// Counts the transcription windows FluidAudio has finished. They finish out of order on several workers and a
/// window can be reported twice, so it counts distinct indices.
final class FinishedWindows: @unchecked Sendable {
    private let lock = NSLock()
    private var done: Set<Int> = []

    /// Records `index` as done and returns how many distinct windows are.
    func finish(_ index: Int) -> Int {
        lock.lock()
        defer { lock.unlock() }
        done.insert(index)
        return done.count
    }
}

/// How far the one-time model download has got, for Home: which model, what it's doing, and how far along the whole
/// download is. The voice (diarizer) models are small and come first; the transcription model is most of the bytes.
struct ModelDownloadProgress: Sendable, Equatable {
    enum Model: Sendable, Equatable {
        case voice, transcription

        /// The share of the whole download this model's own 0…1 maps onto.
        var span: ClosedRange<Double> {
            switch self {
            case .voice: return 0...0.15
            case .transcription: return 0.15...1
            }
        }

        var name: String {
            switch self {
            case .voice: return "Voice models"
            case .transcription: return "Transcription model"
            }
        }
    }

    enum Phase: Sendable, Equatable {
        case listing
        case downloading(file: Int, of: Int)
        case compiling
    }

    let model: Model
    let phase: Phase
    /// The whole download, 0…1.
    let fraction: Double

    /// `modelFraction` is this model's own progress (0…1); it's mapped onto the model's share of the whole download.
    init(model: Model, phase: Phase, modelFraction: Double) {
        self.model = model
        self.phase = phase
        let clamped = min(max(modelFraction.isFinite ? modelFraction : 0, 0), 1)
        fraction = model.span.lowerBound + (model.span.upperBound - model.span.lowerBound) * clamped
    }

    /// A step of `model` with the whole download already at `overall` (0…1).
    init(model: Model, phase: Phase, overall: Double) {
        self.model = model
        self.phase = phase
        fraction = min(max(overall, 0), 1)
    }

    /// What it's doing, for the LCD: "VOICE MODELS · FILE 3 OF 7", "COMPILING TRANSCRIPTION MODEL".
    var label: String {
        switch phase {
        case .listing: return "Finding \(model.name.lowercased())"
        case .downloading(let file, let total) where total > 0:
            return "\(model.name) · file \(min(file + 1, total)) of \(total)"
        case .downloading: return "Downloading \(model.name.lowercased())"
        case .compiling: return "Setting up \(model.name.lowercased())"
        }
    }
}

enum VoiceEngineError: LocalizedError {
    case sampleTooShort
    case noVoiceFound
    case nothingTranscribed

    var errorDescription: String? {
        switch self {
        case .sampleTooShort: return "That sample was too short or too quiet. Try a full sentence, about 10 seconds, close to the phone."
        case .noVoiceFound: return "Couldn't hear a voice in that sample. Try again a little closer to the phone."
        case .nothingTranscribed: return "No speech was found in the recording."
        }
    }
}

/// Everything that touches FluidAudio lives here. All of it runs on-device; the models are
/// downloaded once on first use and cached in Application Support.
actor VoiceEngine {
    static let shared = VoiceEngine()

    private let tuning: VoiceTuning
    private let sampleRate = 16_000

    private var diarizer: OfflineDiarizerManager?
    private var asr: AsrManager?

    init(tuning: VoiceTuning = VoiceTuning()) {
        self.tuning = tuning
    }

    // MARK: Models

    private func diarizerManager(progress: ProgressHandler? = nil) async throws -> OfflineDiarizerManager {
        if let diarizer { return diarizer }
        var config = OfflineDiarizerConfig.default
        #if os(iOS)
        // Smaller batches keep peak memory around 100 MB so iOS doesn't kill the app.
        config.segmentation.batchSize = 8
        #endif
        let manager = OfflineDiarizerManager(config: config)
        // With a progress handler, load the models ourselves so the download reports progress; if that fails,
        // prepareModels() clears the cache and tries again, as it always has.
        if let progress, let models = try? await OfflineDiarizerModels.load(progressHandler: progress) {
            manager.initialize(models: models)
        } else {
            try await manager.prepareModels()
        }
        diarizer = manager
        return manager
    }

    private func asrManager(progress: ProgressHandler? = nil) async throws -> AsrManager {
        if let asr { return asr }
        // v2 is the English-only Parakeet model: better recall on long English meetings.
        let models = try await AsrModels.downloadAndLoad(version: .v2, progressHandler: progress)
        let manager = AsrManager(config: .default)
        try await manager.loadModels(models)
        asr = manager
        return manager
    }

    /// Downloads and warms up both models so the first meeting isn't slow. `progress` is called (on any queue) as the
    /// download goes; models already on the device report nothing and load straight away.
    func prepare(progress: (@Sendable (ModelDownloadProgress) -> Void)? = nil) async throws {
        _ = try await diarizerManager(progress: progress.map { report in Self.handler(for: .voice, report) })
        _ = try await asrManager(progress: progress.map { report in Self.handler(for: .transcription, report) })
    }

    /// Turns FluidAudio's progress for one model into ours.
    private static func handler(
        for model: ModelDownloadProgress.Model,
        _ report: @escaping @Sendable (ModelDownloadProgress) -> Void
    ) -> ProgressHandler {
        { update in
            let phase: ModelDownloadProgress.Phase
            switch update.phase {
            case .listing: phase = .listing
            case .downloading(let completed, let total): phase = .downloading(file: completed, of: total)
            case .compiling: phase = .compiling
            }
            report(ModelDownloadProgress(model: model, phase: phase, modelFraction: update.fractionCompleted))
        }
    }

    // MARK: Enrollment

    /// Turns a ~10 second "I'm Maria, the chair" recording into a voiceprint.
    func voiceprint(forSampleAt url: URL) async throws -> [Float] {
        let diarizer = try await diarizerManager()
        let samples = try AudioConverter().resampleAudioFile(url)
        let speech = Self.trimSilence(samples, sampleRate: sampleRate)
        guard speech.count >= sampleRate * 2 else { throw VoiceEngineError.sampleTooShort }
        let seconds = Double(speech.count) / Double(sampleRate)
        let embeddings = try await diarizer.embedSpans(
            audioSource: ArrayAudioSampleSource(samples: speech),
            spans: [0..<seconds])
        guard let embedding = embeddings.first, embedding.contains(where: { $0 != 0 }) else {
            throw VoiceEngineError.noVoiceFound
        }
        return embedding
    }

    /// How alike two voiceprints are (−1…1). Used to warn when two members sound similar.
    nonisolated static func similarity(_ a: [Float], _ b: [Float]) -> Float {
        VoiceMath.similarity(a, b)
    }

    // MARK: Meeting processing

    func process(
        meetingAt url: URL,
        voices: [EnrolledVoice],
        progress: @escaping @Sendable (ProcessingStage) -> Void
    ) async throws -> [ProcessedLine] {
        // 1. Who spoke when.
        progress(.preparingModels)
        let diarizer = try await diarizerManager()
        progress(.findingSpeakers(0))
        let result = try await diarizer.process(url) { done, total in
            progress(.findingSpeakers(total > 0 ? Double(done) / Double(total) : 0))
        }
        let segments = result.segments
            .filter { $0.durationSeconds >= 0.3 }
            .sorted { $0.startTimeSeconds < $1.startTimeSeconds }
        guard !segments.isEmpty else { throw VoiceEngineError.nothingTranscribed }

        // 2. Match each voice cluster ("S1", "S2"…) to an enrolled member.
        progress(.matchingVoices)
        var centroids: [String: [Float]] = result.speakerDatabase ?? [:]
        for segment in segments where centroids[segment.speakerId] == nil {
            centroids[segment.speakerId] = segment.embedding
        }
        let matches = SpeakerAttribution.matchClusters(centroids, to: voices, tuning: tuning)

        // Per-line voiceprints let a single line overrule its cluster when the voice clearly belongs to someone
        // else, tell us which lines deserve a second look, and teach Minits each member's voice once checked.
        let embeddable = segments.indices.filter { segments[$0].durationSeconds >= 1.0 }
        var lineEmbeddings: [Int: [Float]] = [:]
        if !embeddable.isEmpty, !voices.isEmpty {
            let (source, _) = try AudioSourceFactory().makeDiskBackedSource(from: url, targetSampleRate: sampleRate)
            defer { source.cleanup() }
            let spans = embeddable.map {
                Double(segments[$0].startTimeSeconds)..<Double(segments[$0].endTimeSeconds)
            }
            let vectors = try await diarizer.embedSpans(audioSource: source, spans: spans)
            for (index, vector) in zip(embeddable, vectors) where vector.contains(where: { $0 != 0 }) {
                lineEmbeddings[index] = vector
            }
        }
        // How loud each stretch is: background voices are much quieter than the people at the table.
        let loudness = Self.loudness(of: url, spans: segments.map {
            Double($0.startTimeSeconds)..<Double($0.endTimeSeconds)
        })

        // 3. What was said.
        progress(.transcribing(0))
        let asr = try await asrManager()
        var state = TdtDecoderState.make(decoderLayers: await asr.decoderLayerCount)
        // Long recordings are read in windows; each one finished moves the readout on.
        let windows = FinishedWindows()
        await asr.setWindowHandler { window in
            let done = windows.finish(window.index)
            progress(.transcribing(Double(done) / Double(max(window.windowCount, 1))))
        }
        let transcript: ASRResult
        do {
            transcript = try await asr.transcribe(url, decoderState: &state)
            await asr.setWindowHandler(nil)
        } catch {
            await asr.setWindowHandler(nil)
            throw error
        }
        progress(.transcribing(1))
        let words = buildWordTimings(from: transcript.tokenTimings ?? [])

        // 4. Stitch words onto speaker segments, and decide who said each.
        progress(.assembling)
        let wordsBySegment = Self.assign(words: words, to: segments)
        let spoken = segments.indices.filter { !(wordsBySegment[$0] ?? []).isEmpty }
        let evidence = spoken.map { index in
            SegmentEvidence(
                cluster: segments[index].speakerId,
                start: Double(segments[index].startTimeSeconds), end: Double(segments[index].endTimeSeconds),
                wordCount: wordsBySegment[index]?.count ?? 0,
                embedding: lineEmbeddings[index],
                loudness: loudness?[index] ?? nil)
        }
        let attributions = SpeakerAttribution.attribute(evidence, matches: matches, voices: voices, tuning: tuning)

        var drafts: [ProcessedLine] = []
        for (index, who) in zip(spoken, attributions) {
            let segment = segments[index]
            let segmentWords = wordsBySegment[index] ?? []
            drafts.append(ProcessedLine(
                start: Double(segment.startTimeSeconds), end: Double(segment.endTimeSeconds),
                text: segmentWords.map(\.word).joined(separator: " "),
                speakerID: who.speakerID, speakerName: who.speakerName,
                alternateSpeakerID: who.alternateSpeakerID,
                confidence: Double(max(0, min(1, (who.score - 0.2) / 0.6))),
                needsReview: who.needsReview, reviewNote: who.reviewNote,
                wordStarts: segmentWords.map { Double($0.startTime) },
                reviewKind: who.reviewKind, voiceGroup: who.voiceGroup,
                voiceprint: lineEmbeddings[index]))
        }

        guard !drafts.isEmpty else { throw VoiceEngineError.nothingTranscribed }
        return Self.mergeShortTurns(drafts)
    }

    // MARK: Helpers

    /// The RMS level of each span of the recording (nil for a span it couldn't measure), or nil if the file can't be
    /// read. Reads one span at a time, so a long meeting never sits in memory.
    private static func loudness(of url: URL, spans: [Range<Double>]) -> [Float?]? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let rate = file.processingFormat.sampleRate
        let length = file.length
        var levels: [Float?] = []
        levels.reserveCapacity(spans.count)
        for span in spans {
            let first = AVAudioFramePosition(max(0, span.lowerBound) * rate)
            let last = min(length, AVAudioFramePosition(span.upperBound * rate))
            guard last > first, let buffer = AVAudioPCMBuffer(
                pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(last - first)) else {
                levels.append(nil)
                continue
            }
            do {
                file.framePosition = first
                try file.read(into: buffer, frameCount: AVAudioFrameCount(last - first))
            } catch {
                return nil
            }
            guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else {
                levels.append(nil)
                continue
            }
            var sum: Float = 0
            for i in 0..<Int(buffer.frameLength) { sum += samples[i] * samples[i] }
            levels.append((sum / Float(buffer.frameLength)).squareRoot())
        }
        return levels
    }

    /// Puts each word on the speaker segment it overlaps most, or the nearest one.
    private static func assign(words: [WordTiming], to segments: [TimedSpeakerSegment]) -> [Int: [WordTiming]] {
        var result: [Int: [WordTiming]] = [:]
        var cursor = 0
        for word in words {
            let mid = (word.startTime + word.endTime) / 2
            while cursor < segments.count - 1, Double(segments[cursor].endTimeSeconds) < mid,
                  Double(segments[cursor + 1].startTimeSeconds) <= mid {
                cursor += 1
            }
            // Check the neighbors for the closest segment to this word.
            var bestIndex = cursor
            var bestDistance = Double.infinity
            for index in max(0, cursor - 1)...min(segments.count - 1, cursor + 1) {
                let s = Double(segments[index].startTimeSeconds), e = Double(segments[index].endTimeSeconds)
                let distance = mid < s ? s - mid : (mid > e ? mid - e : 0)
                if distance < bestDistance {
                    bestDistance = distance
                    bestIndex = index
                }
            }
            result[bestIndex, default: []].append(word)
        }
        return result
    }

    /// Joins back-to-back pieces from the same person into one readable line. Lines Review asks about one at a time
    /// stay apart; lines it asks about as a voice (or as background) join others from the same voice, since one
    /// answer covers them all anyway.
    static func mergeShortTurns(_ lines: [ProcessedLine]) -> [ProcessedLine] {
        var merged: [ProcessedLine] = []
        for line in lines {
            if var last = merged.last,
               last.speakerName == line.speakerName,
               line.start - last.end < 1.5,
               last.needsReview == line.needsReview,
               last.reviewKind == line.reviewKind,
               last.reviewKind != .line,
               !last.needsReview || last.voiceGroup == line.voiceGroup,
               last.text.count + line.text.count < 600 {
                let lastSeconds = last.end - last.start, lineSeconds = line.end - line.start
                switch (last.voiceprint, line.voiceprint) {
                case let (a?, b?): last.voiceprint = VoiceMath.mean([a, b], weights: [lastSeconds, lineSeconds])
                case let (nil, b?): last.voiceprint = b
                default: break
                }
                if last.voiceGroup != line.voiceGroup { last.voiceGroup = nil }
                last.end = line.end
                last.text += " " + line.text
                last.wordStarts += line.wordStarts
                last.confidence = min(last.confidence, line.confidence)
                merged[merged.count - 1] = last
            } else {
                merged.append(line)
            }
        }
        return merged
    }

    /// Drops quiet lead-in and trailing silence from a voice sample.
    private static func trimSilence(_ samples: [Float], sampleRate: Int) -> [Float] {
        let frame = sampleRate / 50  // 20 ms
        guard samples.count > frame * 4 else { return samples }
        var energies: [Float] = []
        var i = 0
        while i + frame <= samples.count {
            var sum: Float = 0
            for j in i..<(i + frame) { sum += samples[j] * samples[j] }
            energies.append((sum / Float(frame)).squareRoot())
            i += frame
        }
        guard let peak = energies.max(), peak > 0.005 else { return [] }
        let threshold = peak * 0.08
        guard let first = energies.firstIndex(where: { $0 > threshold }),
              let last = energies.lastIndex(where: { $0 > threshold }) else { return [] }
        let start = max(0, (first - 10) * frame)               // keep ~200 ms padding
        let end = min(samples.count, (last + 11) * frame)
        return Array(samples[start..<end])
    }
}
