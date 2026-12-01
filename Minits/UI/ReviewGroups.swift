import SK1Tokens
import SK1UI
import SwiftUI

// Review's cards for many lines at once: the pile of probable background talk, and a voice asked about once for all
// its lines. Each line inside them is a `ClipRow`.

/// Lines Minits thinks are people who aren't in the meeting (quiet, far off, or a word or two from an unknown voice).
/// An amber lamp and PROBABLY BACKGROUND with how many lines, a hint, then Delete all… and Keep all keys, and Show
/// lines to go through them one by one (play, keep or delete each).
struct BackgroundTray: View {
    let lines: [TranscriptLine]
    let playingLineID: UUID?
    let play: (TranscriptLine) -> Void
    let keep: ([TranscriptLine]) -> Void
    let delete: ([TranscriptLine]) -> Void
    @State private var open: Bool

    init(lines: [TranscriptLine], playingLineID: UUID?, startOpen: Bool = false,
         play: @escaping (TranscriptLine) -> Void,
         keep: @escaping ([TranscriptLine]) -> Void,
         delete: @escaping ([TranscriptLine]) -> Void) {
        self.lines = lines
        self.playingLineID = playingLineID
        self.play = play
        self.keep = keep
        self.delete = delete
        _open = State(initialValue: startOpen)
    }

    var body: some View {
        SKWell {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    SKLamp(color: .warning, lit: true, glow: 3, size: 7, label: "Needs a check")
                    SKCaption("Probably background")
                    Spacer(minLength: 8)
                    SKChip(lineCount(lines.count))
                }
                Text("Quiet or far-off voices that don't sound like anyone in the meeting. Play a few to be sure, then clear them in one go.")
                    .sk1Hint()
                    .fixedSize(horizontal: false, vertical: true)
                LazyVGrid(columns: twoColumns, spacing: 8) {
                    Button { delete(lines) } label: {
                        Label("Delete all…", systemImage: "trash").lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .buttonStyle(.sk1Key(.cream, size: .large))
                    .accessibilityLabel(Text("Delete all \(lines.count) background lines"))
                    Button { keep(lines) } label: {
                        Text("Keep all").lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .buttonStyle(.sk1Key(.cream, size: .large))
                    .accessibilityLabel(Text("Keep all \(lines.count) lines in the transcript"))
                }
                ShowLinesKey(open: $open, count: lines.count)
                if open {
                    ForEach(lines) { line in
                        SKGroove()
                        ClipRow(line: line, isPlaying: playingLineID == line.id, play: { play(line) }) {
                            Button("Keep") { keep([line]) }
                                .buttonStyle(.sk1Key(.cream))
                                .accessibilityLabel(Text("Keep this line"))
                            Button { delete([line]) } label: { Label("Delete…", systemImage: "trash") }
                                .buttonStyle(.sk1Key(.cream))
                                .accessibilityLabel(Text("Delete this line"))
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Every flagged line from one voice, asked about once: the amber lamp and why, how many lines, the speaker (or
/// Guest 2), how long they talked, their longest line to play and read, then the choices as keys (the current guess
/// lit), Someone else…, and Not in the meeting… to delete them all. Show lines lists them, each with its own menu,
/// for the odd line that's someone else.
struct VoiceGroupCard: View {
    let group: VoiceGroup
    let members: [Member]
    let playingLineID: UUID?
    let play: (TranscriptLine) -> Void
    let choose: ([TranscriptLine], Member) -> Void
    let keep: ([TranscriptLine]) -> Void
    /// Name the voice someone who isn't on the list; given the line to name from.
    let name: (TranscriptLine) -> Void
    let delete: ([TranscriptLine]) -> Void
    @State private var open: Bool
    @Environment(\.colorScheme) private var scheme

    init(group: VoiceGroup, members: [Member], playingLineID: UUID?, startOpen: Bool = false,
         play: @escaping (TranscriptLine) -> Void,
         choose: @escaping ([TranscriptLine], Member) -> Void,
         keep: @escaping ([TranscriptLine]) -> Void,
         name: @escaping (TranscriptLine) -> Void,
         delete: @escaping ([TranscriptLine]) -> Void) {
        self.group = group
        self.members = members
        self.playingLineID = playingLineID
        self.play = play
        self.choose = choose
        self.keep = keep
        self.name = name
        self.delete = delete
        _open = State(initialValue: startOpen)
    }

    private var current: Member? { group.speakerID.flatMap { id in members.first { $0.id == id } } }
    private var alternate: Member? {
        group.alternateSpeakerID.flatMap { id in members.first { $0.id == id } }.flatMap { $0.id == current?.id ? nil : $0 }
    }

    var body: some View {
        let p = SK1.palette(for: scheme)
        let sample = group.sample
        let count = group.lines.count
        SKWell {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    SKLamp(color: .warning, lit: true, glow: 3, size: 7, label: "Needs a check")
                    SKCaption(group.reviewNote)
                    Spacer(minLength: 8)
                    SKChip(lineCount(count))
                    Button { play(sample) } label: {
                        Image(systemName: playingLineID == sample.id ? "stop.fill" : "play.fill")
                    }
                    .buttonStyle(.sk1Key(isOn: playingLineID == sample.id))
                    .accessibilityLabel(Text(playingLineID == sample.id ? "Stop" : "Play this voice's longest line"))
                }
                HStack(spacing: 8) {
                    Avatar(initials: speakerInitials(group.speakerName),
                           colorIndex: memberColor(group.speakerID, in: members), size: 28)
                    Text(group.speakerName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(sk1Hex: p.ink))
                        .lineLimit(1)
                    SKCaption("\(group.seconds.clock) of talk", tone: .soft)
                }
                .accessibilityElement(children: .combine)
                Text("“\(sample.text)”")
                    .font(.system(size: 16))
                    .foregroundStyle(Color(sk1Hex: p.ink))
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)

                SKCaption(count == 1 ? "Who said this?" : "Who is this voice? One answer covers all \(count) lines.",
                          tone: .soft)
                LazyVGrid(columns: twoColumns, spacing: 8) {
                    if let current {
                        choiceKey("\(current.name) ✓", isOn: true) { keep(group.lines) }
                            .accessibilityLabel(Text("Keep \(current.name) for all \(count) lines"))
                    } else {
                        choiceKey("Name \(group.speakerName)…", isOn: true) { name(sample) }
                    }
                    if let alternate {
                        choiceKey(alternate.name, isOn: false) { choose(group.lines, alternate) }
                    }
                    Menu {
                        ForEach(members) { member in
                            Button(member.name) { choose(group.lines, member) }
                        }
                        Divider()
                        Button("Someone not listed…") { name(sample) }
                    } label: {
                        Text("Someone else…").lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .menuStyle(.button)
                    .menuIndicator(.hidden)
                    .buttonStyle(.sk1Key(.cream, size: .large))
                    Button { delete(group.lines) } label: {
                        Label("Not in the meeting…", systemImage: "trash").lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .buttonStyle(.sk1Key(.cream, size: .large))
                    .accessibilityLabel(Text("Not in the meeting: delete all \(count) lines from this voice"))
                }
                if count > 1 {
                    ShowLinesKey(open: $open, count: count)
                }
                if open {
                    ForEach(group.lines) { line in
                        SKGroove()
                        ClipRow(line: line, isPlaying: playingLineID == line.id, play: { play(line) }) {
                            Menu {
                                ForEach(members) { member in
                                    Button(member.name) { choose([line], member) }
                                }
                            } label: {
                                Text("Someone else…")
                            }
                            .menuStyle(.button)
                            .menuIndicator(.hidden)
                            .buttonStyle(.sk1Key(.cream))
                            .accessibilityLabel(Text("This line is someone else"))
                            Button { delete([line]) } label: { Label("Delete…", systemImage: "trash") }
                                .buttonStyle(.sk1Key(.cream))
                                .accessibilityLabel(Text("Delete this line"))
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func choiceKey(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).lineLimit(1).minimumScaleFactor(0.7)
        }
        .buttonStyle(.sk1Key(.cream, isOn: isOn, size: .large))
    }
}

/// One line inside a group: its time on an LCD chip, its text, a play key, and the actions under it.
struct ClipRow<Actions: View>: View {
    let line: TranscriptLine
    let isPlaying: Bool
    let play: () -> Void
    @ViewBuilder let actions: Actions
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                SKChip(line.start.clock)
                    .accessibilityLabel(Text("At \(line.start.clock)"))
                Text(line.text)
                    .font(.system(size: 15))
                    .foregroundStyle(Color(sk1Hex: SK1.palette(for: scheme).ink))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: play) {
                    Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                }
                .buttonStyle(.sk1Key(isOn: isPlaying))
                .accessibilityLabel(Text(isPlaying ? "Stop" : "Play this line"))
            }
            HStack(spacing: 8) {
                actions
            }
        }
    }
}

/// Show lines / Hide lines, for a card that holds many.
private struct ShowLinesKey: View {
    @Binding var open: Bool
    let count: Int

    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { open.toggle() }
        } label: {
            Label(open ? "Hide lines" : "Show \(lineCount(count).lowercased())",
                  systemImage: open ? "chevron.up" : "chevron.down")
        }
        .buttonStyle(.sk1Key(.cream))
    }
}

private let twoColumns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

private func lineCount(_ count: Int) -> String { count == 1 ? "1 LINE" : "\(count) LINES" }

/// "ML" for Maria Lopez, "G2" for Guest 2.
func speakerInitials(_ name: String) -> String {
    let parts = name.split(separator: " ").prefix(2)
    let letters = parts.compactMap(\.first).map(String.init).joined().uppercased()
    return letters.isEmpty ? "?" : letters
}

/// The avatar colour of the member with `id`, or nil (the guest colour) for anyone else.
func memberColor(_ id: UUID?, in members: [Member]) -> Int? {
    guard let id, let index = members.firstIndex(where: { $0.id == id }) else { return nil }
    return members[index].colorIndex ?? index
}
