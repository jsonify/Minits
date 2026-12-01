import SK1Tokens
import SK1UI
import SwiftData
import SwiftUI

/// Screen A3 ("Check who said what") and the full transcript, which share the same line cards.
///
/// SK-1 look: Review opens with an LCD (how many lines are left to check, in seven-segment digits). The transcript has
/// the cassette deck (`CassetteDeck`) pinned above it, playing the whole meeting, then a Motions only toggle and a
/// Share key; the line being played is marked with a lit lamp and the list follows it. Each line is a sunken tray: the speaker, the time on an LCD chip and a
/// play key; a flagged line has an amber lamp and the reason, and its choices are keys, the current guess lit.
/// Review asks about a whole voice once (`VoiceGroupCard`) and sets probable background talk aside in one pile
/// (`BackgroundTray`); any line can be deleted, after a question.
struct ReviewView: View {
    @Environment(\.modelContext) private var context
    @Bindable var meeting: Meeting
    let members: [Member]
    let showAll: Bool

    @State private var player = ClipPlayer()
    @State private var deck = MeetingPlayer()
    @State private var motionsOnly = false
    @State private var namingGuest: TranscriptLine?
    @State private var guestName = ""
    @State private var splitting: TranscriptLine?
    @State private var deleting: Deletion?

    /// Lines to delete once the question's answered, and how to ask.
    struct Deletion: Identifiable {
        let id = UUID()
        let lines: [TranscriptLine]
        let title: String
        let message: String
    }

    var body: some View {
        VStack(spacing: 0) {
            if showAll {
                CassetteDeck(player: deck, title: meeting.title, date: meeting.startedAt)
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 12)
                SKGroove()
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        intro
                        if showAll {
                            ForEach(visibleLines) { line in
                                card(line)
                            }
                        } else {
                            let items = meeting.reviewItems
                            if !items.background.isEmpty {
                                BackgroundTray(
                                    lines: items.background, playingLineID: player.playingLineID,
                                    play: playClip,
                                    keep: { lines in meeting.keep(lines); refreshStatus() },
                                    delete: { lines in askToDelete(background: lines) })
                            }
                            ForEach(items.voices) { group in
                                VoiceGroupCard(
                                    group: group, members: members, playingLineID: player.playingLineID,
                                    play: playClip,
                                    choose: { lines, member in meeting.assign(lines, to: member); refreshStatus() },
                                    keep: { lines in meeting.keep(lines); refreshStatus() },
                                    name: { line in
                                        guestName = ""
                                        namingGuest = line
                                    },
                                    delete: { lines in askToDelete(voice: lines) })
                            }
                            ForEach(items.lines) { line in
                                card(line)
                            }
                        }
                    }
                    .padding(20)
                }
                .onChange(of: deck.currentLineID) { _, id in
                    // Follow along while the deck plays.
                    guard showAll, deck.isPlaying, let id, visibleLines.contains(where: { $0.id == id }) else { return }
                    withAnimation(.easeInOut(duration: 0.3)) { proxy.scrollTo(id, anchor: .center) }
                }
            }
        }
        .onAppear {
            guard showAll else { return }
            deck.load(url: meeting.audioURL, duration: meeting.durationSeconds)
        }
        .onChange(of: meeting.lines.count, initial: true) {
            guard showAll else { return }
            deck.marks = meeting.sortedLines.map { MeetingPlayer.Mark(id: $0.id, start: $0.start, end: $0.end) }
        }
        .onDisappear {
            player.stop()
            deck.stop()
        }
        .sheet(item: $splitting) { line in
            SplitLineSheet(text: line.text, start: line.start, end: line.end, wordStarts: line.wordStarts) { index in
                split(line, atWord: index)
            }
        }
        .confirmSheet(
            item: $deleting,
            title: { $0.title },
            message: { $0.message },
            confirmTitle: "Delete",
            confirmSymbol: "trash",
            cancelTitle: "Keep"
        ) { deletion in
            delete(deletion.lines)
        }
        .alert("Who is \(namingGuest?.speakerName ?? "this")?", isPresented: Binding(
            get: { namingGuest != nil }, set: { if !$0 { namingGuest = nil } }
        )) {
            TextField("Name", text: $guestName)
            Button("Cancel", role: .cancel) { namingGuest = nil }
            Button("Save") {
                if let line = namingGuest { renameGuest(line, to: guestName) }
                namingGuest = nil
            }
        } message: {
            Text(namingGuest.map { meeting.linesInVoice(of: $0).count > 1 } == true
                 ? "Every line from \(namingGuest?.speakerName ?? "this voice") will use the name."
                 : "This line will use the name.")
        }
    }

    /// One line. On the transcript its play key plays the deck from that line (pausing it if that line is playing);
    /// on Review it plays just that line.
    private func card(_ line: TranscriptLine) -> some View {
        let onDeck = showAll && deck.currentLineID == line.id
        // An unknown voice can go all at once: everyone at the next table, say.
        var deleteVoice: (() -> Void)?
        if line.speakerID == nil {
            deleteVoice = { askToDelete(voice: meeting.linesInVoice(of: line)) }
        }
        return LineCard(
            line: line,
            members: members,
            expanded: line.needsReview && !showAll,
            isPlaying: showAll ? onDeck && deck.isPlaying : player.playingLineID == line.id,
            isCurrent: onDeck,
            pausesDeck: showAll,
            play: {
                if showAll {
                    deck.toggleLine(MeetingPlayer.Mark(id: line.id, start: line.start, end: line.end))
                } else {
                    player.toggle(lineID: line.id, url: meeting.audioURL, from: line.start, to: line.end)
                }
            },
            choose: { member in assign(line, to: member) },
            confirm: { confirm(line) },
            nameGuest: {
                guestName = ""
                namingGuest = line
            },
            split: { splitting = line },
            delete: { askToDelete(line: line) },
            deleteVoice: deleteVoice)
    }

    private func playClip(_ line: TranscriptLine) {
        player.toggle(lineID: line.id, url: meeting.audioURL, from: line.start, to: line.end)
    }

    // MARK: Header

    @ViewBuilder private var intro: some View {
        if showAll {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Toggle("Motions only", isOn: $motionsOnly)
                        .toggleStyle(.sk1Square)
                        .disabled(meeting.motionMarks.isEmpty)
                    Spacer()
                    OutputKey()
                    ShareLink(item: transcriptText, subject: Text(meeting.title)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.sk1Key(.cream))
                }
                OutputNote()
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                reviewLCD
                HStack(alignment: .top, spacing: 12) {
                    Text(meeting.linesNeedingReview.isEmpty
                         ? "Every line has a speaker. Head to \(meeting.kind.documentName) when you're ready."
                         : "Minits wasn't sure who said these. Tap play to listen, then pick who it was. A voice is asked about once for all its lines, and anything that isn't part of the meeting can be deleted.")
                        .sk1Hint()
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    OutputKey()
                }
                OutputNote()
            }
            .padding(.bottom, 4)
        }
    }

    private var reviewLCD: some View {
        let ink = Color(sk1Hex: SK1.lcdInk)
        let left = meeting.reviewItemCount
        return SKLCD {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(left == 0 ? "ALL CHECKED" : "CHECK WHO SAID WHAT")
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("\(meeting.durationSeconds.clock) · \(meeting.lines.count) LINES")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.8)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 3) {
                    SKSevenSegment(String(format: "%02d", left), digitHeight: 30, spacing: 4)
                        .shadow(color: ink.opacity(0.15), radius: 0, x: 1, y: 1)
                        .opacity(left == 0 ? 0.4 : 1)
                    Text("TO CHECK")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .tracking(1)
                }
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(left == 0
            ? "All checked, \(meeting.lines.count) lines"
            : "\(left) to check, \(meeting.lines.count) lines"))
    }

    private var visibleLines: [TranscriptLine] {
        if !showAll { return meeting.linesNeedingReview }
        let lines = meeting.sortedLines
        guard motionsOnly else { return lines }
        return lines.filter { line in meeting.motionMarks.contains { line.end >= $0 - 30 && line.start <= $0 + 90 } }
    }

    private var transcriptText: String {
        var text = "\(meeting.title)\n\(meeting.startedAt.formatted(date: .long, time: .shortened))\n\n"
        for line in meeting.sortedLines {
            text += "[\(line.start.clock)] \(line.speakerName): \(line.text)\n\n"
        }
        return text
    }

    // MARK: Changes

    private func assign(_ line: TranscriptLine, to member: Member) {
        meeting.assign([line], to: member)
        refreshStatus()
    }

    private func confirm(_ line: TranscriptLine) {
        meeting.keep([line])
        refreshStatus()
    }

    private func renameGuest(_ line: TranscriptLine, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        // A guest's (or a voice's) name applies to every line in that voice; a member's line only changes itself.
        let targets = meeting.linesInVoice(of: line)
        if let member = members.first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            meeting.assign(targets, to: member)
        } else {
            for other in targets {
                other.speakerID = nil
                other.speakerName = trimmed
                other.markChecked()
            }
        }
        refreshStatus()
    }

    // MARK: Deleting

    private var documentName: String { meeting.kind.documentName.lowercased() }

    private func askToDelete(line: TranscriptLine) {
        let words = LineSplit.words(line.text)
        let quote = words.count > 12 ? words.prefix(12).joined(separator: " ") + "…" : line.text
        deleting = Deletion(
            lines: [line],
            title: "Delete this line?",
            message: "“\(quote)” comes out of the transcript, and the \(documentName) you draft from now on won't include it. The recording stays as it is. This can't be undone.")
    }

    private func askToDelete(voice lines: [TranscriptLine]) {
        guard let first = lines.first else { return }
        if lines.count == 1 { return askToDelete(line: first) }
        deleting = Deletion(
            lines: lines,
            title: "Delete every line from \(first.speakerName)?",
            message: "All \(lines.count) lines from this voice come out of the transcript, and the \(documentName) you draft from now on won't include them. The recording stays as it is. This can't be undone.")
    }

    private func askToDelete(background lines: [TranscriptLine]) {
        guard let first = lines.first else { return }
        if lines.count == 1 { return askToDelete(line: first) }
        deleting = Deletion(
            lines: lines,
            title: "Delete \(lines.count) background lines?",
            message: "They come out of the transcript, and the \(documentName) you draft from now on won't include them. The recording stays as it is. This can't be undone.")
    }

    private func delete(_ lines: [TranscriptLine]) {
        let ids = Set(lines.map(\.id))
        if let playing = player.playingLineID, ids.contains(playing) { player.stop() }
        if let current = deck.currentLineID, ids.contains(current) { deck.pause() }
        meeting.delete(lines, in: context)
        if showAll {
            deck.marks = meeting.sortedLines.map { MeetingPlayer.Mark(id: $0.id, start: $0.start, end: $0.end) }
        }
        refreshStatus()
    }

    /// Two people in one line: cut it where the second starts. Both parts go to Review.
    private func split(_ line: TranscriptLine, atWord index: Int) {
        player.stop()
        if deck.currentLineID == line.id { deck.pause() }
        meeting.split(line, atWord: index)
        if showAll {
            deck.marks = meeting.sortedLines.map { MeetingPlayer.Mark(id: $0.id, start: $0.start, end: $0.end) }
        }
        refreshStatus()
    }

    /// Ready once nothing's left to check; the first time it is, Minits learns how everyone sounded.
    private func refreshStatus() {
        meeting.updateReviewStatus()
        meeting.learnVoices(from: members)
        try? context.save()
    }
}

private struct LineCard: View {
    let line: TranscriptLine
    let members: [Member]
    let expanded: Bool
    let isPlaying: Bool
    /// The deck's playhead is on this line (playing or paused).
    var isCurrent = false
    /// The play key drives the deck, so it pauses rather than stops.
    var pausesDeck = false
    let play: () -> Void
    let choose: (Member) -> Void
    let confirm: () -> Void
    let nameGuest: () -> Void
    /// Opens the split sheet, for a line two people spoke.
    let split: () -> Void
    /// Asks, then deletes the line.
    let delete: () -> Void
    /// For an unknown voice: asks, then deletes every line from it.
    let deleteVoice: (() -> Void)?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.audioRoute) private var route

    /// A line needs two words to split.
    private var canSplit: Bool { LineSplit.words(line.text).count > 1 }

    var body: some View {
        let p = SK1.palette(for: scheme)
        SKWell {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    if expanded {
                        HStack(spacing: 6) {
                            SKLamp(color: .warning, lit: true, glow: 3, size: 7, label: "Needs a check")
                            SKCaption(line.reviewNote ?? "Unsure")
                        }
                    } else {
                        speakerMenu {
                            HStack(spacing: 8) {
                                Avatar(initials: initials, colorIndex: colorIndex, size: 28)
                                Text(line.speakerName)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(Color(sk1Hex: p.ink))
                                    .lineLimit(1)
                                if line.needsReview {
                                    SKLamp(color: .warning, lit: true, glow: 3, size: 7, label: "Needs a check")
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Speaker: \(line.speakerName)\(line.needsReview ? ", needs a check" : "")"))
                        .accessibilityHint(Text("Change who said this"))
                    }
                    Spacer(minLength: 8)
                    if isCurrent {
                        SKLamp(color: .orange, lit: true, glow: 4, size: 7, label: "On the deck")
                    }
                    SKChip(line.start.clock)
                        .accessibilityLabel(Text("At \(line.start.clock)"))
                    Button(action: play) {
                        Image(systemName: isPlaying ? (pausesDeck ? "pause.fill" : "stop.fill") : "play.fill")
                    }
                    .buttonStyle(.sk1Key(isOn: isPlaying))
                    .accessibilityLabel(Text(isPlaying ? (pausesDeck ? "Pause" : "Stop")
                                                       : (pausesDeck ? "Play from this line" : "Play this line")))
                }

                Text(line.text)
                    .font(.system(size: 16))
                    .foregroundStyle(Color(sk1Hex: p.ink))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)

                if isPlaying, let device = route.deviceName {
                    // The key is lit but the sound may be in a car outside: say where it's going.
                    HStack(spacing: 6) {
                        SKLamp(color: .orange, lit: true, glow: 3, size: 7, label: "Playing elsewhere")
                        SKCaption("Playing on \(device)", tone: .soft)
                    }
                }

                if expanded { choices }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: 8) {
            SKCaption("Who said this?", tone: .soft)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                if let current = member(line.speakerID) {
                    choiceKey("\(current.name) ✓", isOn: true) { confirm() }
                        .accessibilityLabel(Text("Keep \(current.name)"))
                } else {
                    choiceKey("Name \(line.speakerName)…", isOn: true) { nameGuest() }
                }
                if let alternate = member(line.alternateSpeakerID), alternate.id != line.speakerID {
                    choiceKey(alternate.name, isOn: false) { choose(alternate) }
                }
                speakerMenu {
                    Text("Someone else…")
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .buttonStyle(.sk1Key(.cream, size: .large))
                if canSplit {
                    Button(action: split) {
                        Label("Two people…", systemImage: "scissors")
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .buttonStyle(.sk1Key(.cream, size: .large))
                    .accessibilityLabel(Text("Split this line"))
                    .accessibilityHint(Text("For a line two people spoke: pick where the second one starts"))
                }
                Button(action: delete) {
                    Label("Delete line…", systemImage: "trash")
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .buttonStyle(.sk1Key(.cream, size: .large))
                .accessibilityHint(Text("For background talk or anything that isn't part of the meeting"))
            }
        }
    }

    /// One answer as a key; the current guess is lit with the orange bar.
    private func choiceKey(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .buttonStyle(.sk1Key(.cream, isOn: isOn, size: .large))
    }

    /// The members to pick from, a way to name someone else, and (on a flagged line) keeping the guess. Give it a
    /// button style.
    private func speakerMenu<MenuLabel: View>(@ViewBuilder label: () -> MenuLabel) -> some View {
        Menu {
            ForEach(members) { member in
                Button(member.name) { choose(member) }
            }
            Divider()
            Button(line.speakerID == nil ? "Name \(line.speakerName)…" : "Someone not listed…") { nameGuest() }
            if line.needsReview {
                Button("Keep \(line.speakerName)") { confirm() }
            }
            if canSplit && !expanded {
                Divider()
                Button("Split this line…", systemImage: "scissors") { split() }
            }
            Divider()
            if !expanded {
                Button("Delete line…", systemImage: "trash", role: .destructive) { delete() }
            }
            if let deleteVoice {
                Button("Not in the meeting: delete all of \(line.speakerName)…", systemImage: "person.slash",
                       role: .destructive) { deleteVoice() }
            }
        } label: {
            label()
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
    }

    private func member(_ id: UUID?) -> Member? {
        guard let id else { return nil }
        return members.first { $0.id == id }
    }

    private var colorIndex: Int? { memberColor(line.speakerID, in: members) }

    private var initials: String { speakerInitials(line.speakerName) }
}
