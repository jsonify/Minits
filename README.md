# Minits

Record a board meeting or an ad-hoc meeting on one iPhone (or Mac), find out who said what, and get draft minutes or a summary. Everything runs on the device: the recording, each member's voiceprint, the transcript and the minutes or summary never leave it.

## How it works

**First run.** A fresh install opens with a one-time intro, full screen on iPhone and as a sheet on Mac. It has a WELCOME LCD, the three steps (record, who said what, minutes or a summary) as numbered trays, a teal *On this device* note, an amber *Before you record* reminder to tell everyone they're being recorded, and the microphone's state as a lamp. The orange **Allow microphone** key asks for the mic once, then becomes **Get started**; **Not now** skips asking, and roll call asks later instead. If the mic is off, a red lamp says where to turn it on, and on iPhone an **Open Settings** key goes there. The intro doesn't come back after that. Anyone updating from a version without it (members or meetings already saved) never sees it. To see it again, delete and reinstall the app.

1. **Pick the kind of meeting on Home.** Two cream keys under START A MEETING: *Board meeting* gets formal minutes; *Ad-hoc meeting* gets a plain summary. Each shows what you get and an example line. The one you used last is lit with SK-1's orange bar. Tapping a key opens roll call with that kind selected; you can still switch it there.
2. **Voice roll call.** Roll call shows an LCD with how many are here and how many of them have a voice saved, then the members (ad-hoc: *People*) as rows in one tray: tap a row to mark someone here or not (an indicator square shows which). Each row has a cream **⋯** key (the same items on touch and hold, or right-click on Mac): **Edit name and role…**, **Record voice** / **Re-record voice**, **Forget voice…** and **Remove…**. Forgetting a voice keeps the person on the list but deletes their voiceprint, so new meetings show them as a guest until they record again. Removing someone takes them off the list with their voice. Both ask first in an SK-1 sheet, and past transcripts keep their names either way. **Edit…** opens the member sheet with their name and role filled in; their saved voice stays. If you change the name, a **Rename in past transcripts** toggle (off by default) also renames every line already marked as them. Minutes and summaries already written keep the old name until you redraft. Each member keeps their avatar colour: a new member gets the first colour nobody has, and removing someone doesn't recolour the rest. A teal lamp means the voice is saved; otherwise the row has a **Record** key. **Add member or guest** (ad-hoc: **Add person**) opens a sheet with LCD text fields for the name and an optional role; once added, their voice sample starts. The second field follows the meeting: a board meeting asks for a **Role** (*Chair, Treasurer, Member…*), an ad-hoc meeting for an optional **Note** (*Mom, Coach, Neighbor…*) shown next to their name, so a family or club get-together doesn't need board titles. The line to read is the board one (*"…the board's treasurer…"*) only in a board meeting; otherwise it's an everyday sentence. The meeting name is an LCD text field too, and the orange **Start meeting** key sits at the bottom. Each member says one sentence (about 10 seconds). [FluidAudio](https://github.com/FluidInference/FluidAudio) turns it into a voiceprint, saved for future meetings. The voice sample sheet works like the recording screen: an LCD with a status lamp, the member's name and role, the elapsed time and the input level, the line to read in a tray, and the orange **Record** key. **Stop** (charcoal, red lamp) works after 4 seconds and stops on its own at 15. If the new voice sounds a lot like another member's, an amber lamp says so. Optional in an ad-hoc meeting: saved members start as not here, and anyone without a voice shows as Guest 1, Guest 2…
3. **Record.** One tap. Keeps recording with the screen locked. The recording screen has one big LCD: a red REC lamp that blinks while recording ("PAUSED" when paused), the kind of meeting and how many are here, the elapsed time in seven-segment digits and the input level. Under it, three keys: **Pause/Resume**, the orange **Mark motion** key (board meeting: tap it when someone makes a motion or the board votes) or **Mark moment** (ad-hoc meeting: tap it when something is decided), and the charcoal **End** key with a red lamp, which asks before it stops. The question is an SK-1 sheet, not a system alert: *End the meeting?*, what happens next, an LCD with what's been recorded (`01:13 RECORDED · 2 MOMENTS`), then the charcoal **End and make the transcript** key (red lamp) over a cream **Keep recording** key. Each mark shows as a chip such as `MOTION 1 · 12:04` in the tray above the keys. If a call or another app interrupts, the recording pauses and an amber lamp says so; tap Resume to keep going.

   **On the lock screen (iPhone).** While it records, a Live Activity shows on the lock screen and in the Dynamic Island. On the lock screen it's an olive LCD with the red REC lamp (PAUSED or INTERRUPTED when paused), the kind of meeting and how many are here, the elapsed time, how many motions or moments are marked and the meeting's name, with a **Pause/Resume** key and the orange **Mark motion** (or **Mark moment**) key under it. Both keys work without unlocking. The Dynamic Island shows the lamp and the time; touch and hold it for the keys. Tap anywhere else to open Minits. It goes away when the meeting ends, and at the next launch if the app was closed mid-meeting. Turn it off in Settings › Minits › Live Activities.
4. **Who said what.** After the meeting, FluidAudio splits the recording by voice, matches each voice to a saved voiceprint, and transcribes it (Parakeet, English). Over a long meeting the splitter often hears one person as two or three voices (they moved, leaned back, got quieter); a voice that clearly sounds like a member, or like a voice already given to them, goes to that member too instead of becoming a guest. Unknown voices that sound alike are one guest. A line needs at least 1.5 seconds of voice to overrule its voice's match on its own; shorter lines go with their voice. Lines from an unknown or doubtful voice that are much quieter than the people at the table (about 10 dB down), or just a word or two from an unknown voice, are set aside as probable background talk. While it works, an LCD shows a blinking WORKING lamp with the step (`STEP 4 OF 5`), what it's doing, how far along it is as a percentage and a bar of cells, plus a playful word that changes every few seconds (*Percolating…*, *Discombobulating…*, *Herding syllables…*) and the time so far. The playful word is only for fun; the line above it always says the real step. Transcription reports real progress as FluidAudio finishes each window of the recording, so the percentage moves through the long transcription step instead of sitting at one number. Steps that report nothing (loading the models, matching voices) creep toward where they end, slowing as they get close, and the readout never goes backwards. If it fails, a red lamp shows the error and the orange **Try again** key starts over; the recording is kept. When it's done, a segmented control switches between **Review** (with how many lines need a look, e.g. `REVIEW · 3`), **Transcript** and **Minutes** or **Summary**.
5. **Review.** Minits asks only what it has to, and asks about a whole voice once. An LCD shows how many questions are left (a voice counts once, however many lines it has; so does the background pile), and the Review tab and Home show the same count. From the top:
   - **Probably background.** One tray holds the lines that sound like people who aren't in the meeting (the next table, a waiter, a TV): an amber lamp, how many lines, **Delete all…** and **Keep all**, and **Show lines** to go through them one by one, each with a play key, **Keep** and **Delete…**. Background lines nobody has kept are left out of the minutes or summary.
   - **A voice to check.** An unknown voice (*Guest 2*) or one Minits isn't sure of gets one card for all its lines: why it's asking, how many lines and how long they talked, their longest line to play and read, then the choices as keys (the current guess lit). The answer covers every line. **Not in the meeting…** deletes them all. **Show lines** lists each one, with **Someone else…** for the odd line that's someone else and **Delete…**.
   - **A line to check.** A line that sounds more like another member than its voice does, or a close call between two members, is asked about on its own: an amber lamp with the reason and its choices as keys, the current guess lit with the orange bar. Play the line, tap the right name, **Someone else…** for the full list, or **Delete line…**.

   Every delete asks first, in an SK-1 sheet, and the recording itself is never cut. On the Transcript tab, a line's speaker menu has **Delete line…**, and an unknown voice's lines also have **Not in the meeting: delete all of Guest 2…**. Unknown voices show as Guest 1, Guest 2… and can be named once for all their lines.

   **Minits learns each voice.** Once every line in a meeting is checked, Minits averages what each member with a saved voice sounded like in it (lines of 2 seconds or more, at least 20 seconds in all, leaving out any that sound nothing like them) and blends it into what it's learned about them. The next meeting matches them against both their voice sample and how they sound at the real table, so it should ask less each time. It happens once per meeting, on the device. Re-recording someone's voice or forgetting it starts this over. If two people spoke in one line, tap **Two people…** (or **Split this line…** in a Transcript line's speaker menu): tap the first word the second person says, check the two parts and their start times, and tap **Split**. Both parts go to Review with the same choices, so you pick who said each. A part can be split again for a third voice. Lines transcribed from now on keep each word's start time, so the cut lands exactly where the word starts; older lines estimate it from how far through the text the cut is, and the sheet says so. The Transcript tab shows every line, with a **Motions only** toggle and a **Share** key, under a cassette deck that plays the whole meeting (see **Transcript playback**).
6. **Minutes or summary.** On iOS 26 / macOS 26 with Apple Intelligence, the write-up is drafted on-device:
   - *Board meeting:* formal minutes (attendance, discussion, motions with mover/seconder/vote, action items).
   - *Ad-hoc meeting:* a summary (what it was about, topics discussed, decisions, action items, open questions).

   Apple Intelligence has a safety filter that sometimes refuses ordinary meeting talk (money, health, a dispute, a garbled line). Minits asks for Apple's gentler setting meant for summarizing your own text, and reads the meeting in parts. If the filter still refuses a part, the draft skips just that part: its notes become a `[CHECK]` line with its times, and a line under the draft says which times to fill in from the transcript (*[CHECK] Apple Intelligence's content filter wouldn't summarize 12:30–18:05.*). Only if it refuses every part, or the final write-up, do you get the outline, with the message *Apple Intelligence's safety filter flagged this meeting, which it often does by mistake on ordinary talk.*

   **Have Claude write it instead.** Under the draft keys (or under the orange key before there's a draft), **Copy for Claude** copies a ready-made request: what to write, asking for the minutes or summary alone (no introduction, closing remarks or questions; unclear spots marked `[CHECK]` instead) (formal minutes or a summary, with the same sections and rules as the on-device draft), the meeting's title, date, length and who was there with their roles, any marked motions or moments, and the whole transcript (talk set aside as background left out). A teal *Copied* note says what to do next. Paste it into the Claude app or a Claude project, copy Claude's reply, then tap **Paste**: the reply becomes the draft, ready to edit, export as a PDF or share. Pasting over an existing draft asks first. If the clipboard is empty, or still holds the request rather than Claude's reply, a red note says so. Nothing leaves the device unless you paste it somewhere yourself.

   Without Apple Intelligence you get an outline built from the transcript instead: likely decisions and action items pulled out by phrases like "agreed" or "I'll", each marked spot quoted, and (for ad-hoc meetings) the full transcript.

   The orange key drafts it. While it works, the key gives way to the same working LCD as the transcript: the step (`READING PART 2 OF 3`, then `WRITING THE SUMMARY`), a percentage that creeps on while Apple Intelligence writes, a playful word and the time so far; lines still to check get an amber note first. The draft is editable in a tray under a teal DRAFT lamp, with **Redraft** (asks first), **Copy**, **PDF** and the orange **Share** key. If drafting fails you get the outline, with the error shown above it.

   **PDF** makes a plain, printable PDF (black on white, not the SK-1 look) named after the meeting, e.g. `October Board Meeting.pdf`: the meeting's title and date, for a board meeting the attendance (members here and absent, with their roles), then the minutes or summary as edited, with Markdown headings (`#`, `**Bold line**`, ALL-CAPS lines and the section names the drafts use) and bulleted or numbered lists kept, and *Page 1 of 3* at the foot of each page. Pages break between lines and never end on a heading. Paper is US Letter in regions that use US measurements, A4 elsewhere. On iPhone it opens the share sheet (Save to Files, Mail, AirDrop, Print…); on Mac it opens a save panel. It's made on the device, with no network.

**Transcript playback.** The Transcript tab has a 1970s-style cassette deck pinned above the lines. The meeting is a cassette in a smoky window, between the VOLUME and SPEED knobs, with its title and date handwritten on the index label, SIDE A and a tape length (C30 to C120, the shortest the meeting fits on one side of). While it plays, the reels turn and the tape winds from the left reel to the right, so you can see how far in you are. With Reduce Motion the reels stay still, but the tape still moves across. The **VOLUME** knob (0 to 10) sits to the left of the cassette and the **SPEED** knob (0.75×, 1×, 1.25×, 1.5×, 2×) to the right. Drag up or down to turn a knob; with VoiceOver, swipe up or down. Under the cassette:
- Two backlit VU meters. Recordings are mono, so they show **AVG** (average level) and **PEAK**; a stereo file would show LEFT and RIGHT.
- Piano keys: **STOP** (stops and rewinds to the start), **◀◀** and **▶▶** (10 seconds back or forward), **PLAY** and **PAUSE**. PLAY and PAUSE stay down while they're on.
- A tape counter showing the position and the length.

The line being played has a lit orange lamp, and the list scrolls to follow it. A line's play key plays the deck from just before that line; tap it again to pause. The deck stops when you leave the tab. The Review tab still plays one line at a time.

**Where sound plays (iPhone).** iOS plays sound on the last device that connected, so a phone still paired with a car's Bluetooth plays into the car even after you've stepped out, and you hear nothing. Review and the Transcript tab have an **AirPlay** key (next to Review's hint, and between **Motions only** and **Share** on the Transcript tab) that opens iOS's list of outputs, so you can switch back to the iPhone without leaving the app. While sound goes to another device, the key is lit with the orange bar and an orange lamp says where it's going (*Sound is playing on Car Audio.*). A line that's playing says so under its text (*Playing on Car Audio*). On the Mac there's no key: sound goes wherever the menu bar's Sound menu sends it.

**Redoing who said what.** On a finished meeting's screen, **Edit › Redo who said what…** makes the transcript again from the recording, with the voices and matching Minits has now. It asks first: names you've picked, splits and deletions start over, and the minutes or summary you've written stays as it is. Use it on a meeting recorded before an update to see the update's matching.

**Renaming or deleting a meeting.** On a meeting's screen, the **Edit** menu (top right) has **Rename…** and **Delete meeting…**. On Home, touch and hold (right-click on Mac) a past meeting for the same two. Rename opens an LCD text field. Delete asks first, then removes the recording, transcript and write-up from the device; from the meeting's screen it also goes back to Home. Neither is offered while a meeting is recording or processing.

**People.** Home has a cream **People** key under the meeting keys. It opens a list of everyone saved, with an LCD of how many there are and how many have a voice, and the same **⋯** key on each row as at roll call: edit, record or re-record, forget a voice, or remove someone. You can add people there too, outside a meeting; the field is **Role or note**, used as the role in board minutes and shown next to the name anywhere else.

The voice and transcription models download once on first use (a few hundred MB, Wi-Fi recommended). After that the app works offline. Until they're on the device, Home shows a **One-time setup** tray with a **Download now** key. While it downloads, an LCD there shows a blinking DOWNLOADING lamp, which model and step it's on (e.g. `TRANSCRIPTION MODEL · FILE 3 OF 5`, then `SETTING UP TRANSCRIPTION MODEL`), how far along the whole download is as a percentage, and a bar of cells. On iPhone the screen stays on until it's done. If it fails, a red lamp shows why and the key reads **Try again**.

## Look

Minits uses the SK-1 look (cream chassis, sunken trays, raised keys, olive LCD, orange only for the main action) from [SK1Kit](https://github.com/jsonify/SK1Kit), a Swift package shared with Skreener (`SK1Tokens` and `SK1UI`, version 0.3.0 or later). It follows the system's Light or Dark Mode. Every screen is built from SK1Kit's components. The only colours of Minits' own are the member avatars (SK-1 has none for people), in `UI/Shared.swift`, and the transcript's cassette deck (`UI/CassetteDeck.swift`): the cassette and the warm VU meter faces are drawn as physical objects, so they look the same in Light and Dark Mode, apart from the meters' backlight dimming as the LCD's does. The deck's knobs use SK1Kit's knob maths (`SK1.KnobScale`).

**App icon.** The icon is the recording screen in miniature: the olive LCD in its sunken bezel with a red REC lamp and the input level as a waveform, over Pause, the orange Mark key and End. On iOS 18 and later it has a Dark Mode version on the charcoal chassis (dark keys, LCD dimmed as in the app), which the home screen uses when it's set to dark icons. The Mac icon follows the macOS icon grid (a rounded square with a margin and shadow). It's drawn as SVG by `Tools/app-icon/make_icon.py` from SK1Kit's colours, and `Tools/app-icon/render.js` renders the PNGs in `Minits/Assets.xcassets/AppIcon.appiconset` (needs Python 3, Node and Playwright with Chromium):

```bash
python3 Tools/app-icon/make_icon.py && node Tools/app-icon/render.js
```

## Build it (Mac, free Apple ID is fine)

Requirements: a Mac with Xcode 16 or newer (Xcode 26 to get the Apple Intelligence minutes), and [Homebrew](https://brew.sh).

```bash
brew install xcodegen
git clone https://github.com/jsonify/Minits.git
cd Minits
git config core.hooksPath .githooks   # once per clone: regenerate the project after every pull (see below)
xcodegen
open Minits.xcodeproj
```

In Xcode:

1. **Signing.** Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and fill in your Team ID and a bundle ID your team owns (`com.jsonify.minits` is taken). Run `xcodegen` again. The Live Activity extension uses the same team and your bundle ID plus `.recording`, so there's nothing more to set. `Local.xcconfig` is gitignored and survives every `xcodegen` run, so you set this once. (Picking a team in **Signing & Capabilities** also works, but `xcodegen` resets it.) Your Team ID is under Xcode › Settings › Accounts, or Membership details on developer.apple.com. A free Personal Team works too.
2. **Mac:** choose *My Mac* as the run destination and press ⌘R. A Mac build doesn't expire.
3. **iPhone:** plug it in, choose it as the destination, press ⌘R.
   - First time: on the iPhone, turn on **Settings › Privacy & Security › Developer Mode**, then trust your profile in **Settings › General › VPN & Device Management**.
   - With a free Apple ID the iPhone app stops opening after **7 days**. Plug in and press ⌘R again to renew it; your saved voices and meetings stay.

**TestFlight (paid developer account).** To install on your iPhone from the TestFlight app instead of a cable, with builds that last 90 days:

1. Once: in [App Store Connect](https://appstoreconnect.apple.com), **My Apps › + › New App**, platform iOS, with the bundle ID from your `Config/Local.xcconfig`. Your Apple ID must be added in Xcode › Settings › Accounts.
2. Each build: run `Tools/testflight.sh`. It regenerates the project, archives a Release build with the current time as the build number (`yyyymmddHHMM`), and uploads it. `Tools/testflight.sh --no-upload` archives only, to check signing.
3. After App Store Connect finishes processing (usually 10 to 15 minutes), install it from the TestFlight app on the iPhone. The first time, add yourself under **TestFlight › Internal Testing**.

The app declares `ITSAppUsesNonExemptEncryption = NO`, so uploads don't stop on the export-compliance question. A TestFlight install has its own copy of saved members and meetings, separate from a build installed from Xcode under a different bundle ID.

**Keep the project current after every `git pull`.** `Minits.xcodeproj` is generated, not committed, so an old copy doesn't know about new packages or files. With the hooks turned on (`git config core.hooksPath .githooks`, once per clone), git runs `xcodegen` for you after `git pull`, `git merge`, switching branches and `git rebase`, including when you pull from Xcode. If Xcode is open, it reloads the project. Without the hooks, run `xcodegen` yourself after every pull. If `xcodegen` isn't installed, the hook says so and the pull still goes through. Check whether the hooks are on with `git config core.hooksPath` (it prints `.githooks`).

If you skip the regenerate, the build fails. It fails with *Unable to resolve module dependency: 'SK1Tokens'*, or, after a file was removed or added, *Build input file cannot be found: '…/Minits/UI/Theme.swift'*. Xcode fetches the Swift packages (FluidAudio, SK1Kit) on the first build after that. When `project.yml` raises a package's version and Xcode keeps the old one (for example *Cannot find 'SKTextField' in scope* while SK1Kit still shows 0.2.0 under Package Dependencies), use **File › Packages › Update to Latest Package Versions**; if it still can't resolve them, use **File › Packages › Reset Package Caches**.

## Project layout

```
project.yml                 XcodeGen spec (one app target for iOS 17+ and macOS 14+, the iOS Live Activity extension; packages FluidAudio, SK1Kit)
Config/Signing.xcconfig     App bundle ID and team defaults; includes your gitignored Config/Local.xcconfig
.githooks/                  Git hooks that run xcodegen after a pull, merge, branch switch or rebase (turn on: git config core.hooksPath .githooks)
.github/workflows/ci.yml    CI: builds the app for iOS and macOS and runs MinitsEvalTests on every push and PR
Minits/
  MinitsApp.swift           App entry, navigation
  Models/Models.swift       SwiftData: Member, Meeting, TranscriptLine (with each word's start time)
  Models/LineSplit.swift    Cutting a line in two at a word: the two texts and the time the second starts
  Models/MeetingReview.swift  What Review does: voices asked about once, the background pile, deleting lines, learning each member's voice
  Audio/                    16 kHz mono WAV recorder, clip playback
  Audio/MeetingPlayer.swift Whole-meeting playback for the cassette deck: transport, volume, speed, meters, current line
  Audio/AudioRoute.swift    Where sound plays on iPhone (this iPhone, or Bluetooth/AirPlay by name), kept current
  Voice/VoiceEngine.swift   FluidAudio: voiceprints, diarization, transcription, how loud each line is
  Voice/SpeakerAttribution.swift  Who said each line from voiceprints alone: clusters to members, voice groups, background talk (no FluidAudio)
  Minutes/MinutesWriter.swift  Minutes (board) or summary (ad-hoc): Apple Intelligence draft, or outline fallback
  Export/MinutesPDF.swift   The minutes or summary as a printable PDF (Core Text; reads the draft's Markdown, paginates)
  LiveActivity/             The recording's Live Activity: its attributes and Pause/Mark intents (shared with the extension), and starting/updating/ending it
MinitsRecordingWidget/      Widget extension (iOS): draws the recording's Live Activity on the lock screen and in the Dynamic Island
  UI/                       Screens (home, roll call, recording, review, transcript, minutes/summary)
  UI/MeetingTitleSheet.swift Rename a meeting (from Home and the meeting screen)
  UI/SplitLineSheet.swift   Split a line two people spoke: tap where the second voice starts
  UI/ReviewGroups.swift     Review's Probably background tray and the card that asks about a whole voice once
  UI/CassetteDeck.swift     The transcript's cassette deck: cassette and reels, VU meters, knobs, piano-key transport, counter
  UI/OutputKey.swift        The AirPlay key (opens iOS's output list) and the note shown while sound plays elsewhere
  UI/IntroView.swift        The first-run intro: how it works, on this device, the consent reminder, the microphone
  UI/Shared.swift           Member avatars, the app's SK-1 ink tint, and the iPhone inline title
  UI/PeopleView.swift       The People screen, and each person's ⋯ menu and sheets (edit, voice, forget, remove)
  UI/ConfirmSheet.swift     SK-1 confirmation sheet (end the meeting, forget a voice, remove someone)
  UI/WorkingReadout.swift   The working LCD (step, percentage, playful words, time so far) for the transcript and write-up
  Assets.xcassets/AppIcon.appiconset  The app icon: iOS light and dark (1024 px), Mac at every size
  Eval/                     Speaker-attribution scoring and labeling (not part of the app; used by tests and the eval tool)
Tools/app-icon/             Draws the app icon (make_icon.py) and renders it into Minits/Assets.xcassets/AppIcon.appiconset (render.js)
Tools/testflight.sh         Archives a Release iPhone build and uploads it to App Store Connect for TestFlight
Tools/minits-eval/          `minits-eval` command-line tool (macOS): check, label, spotcheck, run, compare
Tests/MinitsEvalTests/      Unit tests for Eval/ and Voice/SpeakerAttribution.swift (run on a Mac, no iPhone needed, no FluidAudio)
Tests/MinitsTests/          Tests for Voice/ and Minutes/ (VoiceTuning, model download progress, merging turns, a VoiceEngine snapshot test, the outline fallback; needs FluidAudio + a Mac)
Tests/MinitsScreenTests/    Screenshots of every screen from sample data (ScreenFixtures.swift), and tests of member and meeting edits, Review's actions and voice learning, and the PDF export; run on the iOS Simulator
docs/specs/                 Feature specs
docs/research/              Competitive research and feature ideas (competitive-features.md)
```

## Tests

```bash
xcodegen
xcodebuild test -scheme MinitsEvalTests -destination 'platform=macOS'
xcodebuild test -scheme MinitsTests -destination 'platform=macOS'
MINITS_SNAPSHOT_DIR=/tmp/minits-screens xcodebuild test -scheme MinitsScreenTests -destination 'platform=iOS Simulator,name=iPhone 16'
```

CI (GitHub Actions, `macos-latest`) runs `xcodegen`, builds the `Minits` scheme for the iOS Simulator and for macOS without signing, runs `MinitsEvalTests` and `MinitsScreenTests`, and lists compiler warnings in `Minits/UI` and `MinitsApp.swift` in the run summary (any warning there fails the run). It doesn't run `MinitsTests`, which needs the models.

### Screenshots

`MinitsScreenTests` renders every screen from sample data: Home (empty and with meetings), roll call (board and ad-hoc), Add member, the voice sample, recording, processing, a failed meeting, Review, the transcript (with the cassette deck at rest), the cassette deck mid-meeting while it plays, a summary not yet written, finished minutes, the Edit member and Rename meeting sheets, People (with people and empty), Add person for an ad-hoc meeting, the End the meeting and Forget voice sheets, the working LCD (writing a summary, and partway through the transcript), Home's model download tray (downloading, and failed), the first-run intro (before the mic is asked, and with the mic off), Review and the transcript while sound goes to a car's Bluetooth (AirPlay key lit, the note showing), the Split line sheet (before and after picking a word), Review's Probably background tray and a voice card with their lines shown, and the Delete every line and Redo who said what sheets. The Review screen's sample meeting has a background pile, a visitor asked about once for three lines, and two lines asked about on their own. Each one is rendered in light and dark, at an iPhone width (390 pt) and a wide window's (720 pt, about the Mac's). The screens are shown without starting the mic or the models. It checks that each screen renders, not that it matches a saved image.

- **On a PR:** open the CI run's Summary page and download the `minits-screens` artifact (PNGs at 2x, named like `10-review-iphone-dark.png`).
- **Locally:** run the command above. With `MINITS_SNAPSHOT_DIR` set (on the command line, as `TEST_RUNNER_MINITS_SNAPSHOT_DIR`, or in the scheme's environment) the PNGs are written there. Either way they're attached to the test results in Xcode's Report navigator.
- **The sample data** is in `Tests/MinitsScreenTests/ScreenFixtures.swift`. Add a state there and a line in `ScreenSnapshotTests.swift` when a screen gains one.

`MinitsTests` downloads FluidAudio's models on first run and needs a Mac with a Neural Engine (Apple Silicon) — the ASR model crashes on Intel Macs.

## Tuning

Voice-matching thresholds live in `VoiceTuning` in `Voice/SpeakerAttribution.swift` and default to hand-picked values (`VoiceEngine.shared` always uses the defaults). Raise `sureSimilarity` to flag more voices for review; lower it to flag fewer. `sameVoiceSimilarity` is how alike two voice clusters must be to count as one person; `lineEvidenceSeconds` is how long a line must be to overrule its voice; `backgroundLoudness`, `backgroundSeconds` and `backgroundWords` decide what's set aside as background. The eval harness (`docs/specs/speaker-eval-harness/`) overrides these per run instead of editing code.

## Measuring speaker attribution

`minits-eval` scores `VoiceEngine` against labeled sessions in `eval/` (audio is git-ignored; see the spec for the folder layout). To record a session, follow [`docs/specs/speaker-eval-harness/recording-guide.md`](docs/specs/speaker-eval-harness/recording-guide.md).

```bash
xcodebuild -scheme minits-eval build
minits-eval check eval/2026-11-02-pub            # missing/misnamed files, unconverted .m4a, short samples, no clap
minits-eval label eval/2026-11-02-pub            # labels.json from tracks/<member>.wav (clap-synced)
minits-eval spotcheck eval/2026-11-02-pub        # 20 clips + checklist to verify labels by ear (aim for 19/20)
minits-eval run eval/ --out before.json          # per-session and overall metrics
minits-eval run eval/ --sure-similarity 0.55 --out after.json
minits-eval compare before.json after.json
```

## Tips for good results

- Put the phone in the middle of the table. For a big room, a USB or Lightning conference mic helps a lot.
- Record voice samples with the phone about where it will sit during the meeting.
- Let everyone know the meeting is being recorded (California and some other states require everyone's consent).

## Not yet

- Live transcript while recording (the transcript is made after the meeting ends).
