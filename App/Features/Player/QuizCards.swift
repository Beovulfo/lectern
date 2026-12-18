import AVFoundation
import PlayerCore
import SwiftUI

/// After a topic, in the transcript card: "Your turn" (Recall) or "Any notes?" (Lectern mode) while the
/// player waits, and one "with AI" button after the last topic. Minimal on purpose: the dock's mic
/// does the rest.
struct QuizTurnCard: View {
    let prompt: QuizSession.Prompt
    let mode: QuizMode
    private var handsFree: Bool { mode.opensMic }
    private var isNotes: Bool { mode.kind == .notes }

    static func caption(_ mode: QuizMode) -> String { mode.kind == .notes ? "Any notes?" : "Your turn" }
    static let notesQuestion = Quiz.notesQuestion
    @Environment(AudioPlayer.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var nudge = false

    var body: some View {
        VStack(spacing: 10) {
            Text(Self.caption(mode))
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .tracking(1.2)
                .foregroundStyle(Theme.accent)
            Text(prompt.title)
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
            Text(isNotes ? Self.notesQuestion : Quiz.question)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(Theme.inkMuted)
            Image(systemName: handsFree ? "waveform" : "arrow.down")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .offset(y: nudge ? 6 : 0)
                .symbolEffect(.variableColor.iterative, options: .repeating, isActive: handsFree)
                .padding(.top, 14)
                .accessibilityHidden(true)
            if handsFree, VoiceCommandModels.shared.isDownloading {
                Label("One moment: getting voice commands ready", systemImage: "arrow.down.circle")
                    .font(.footnote)
                    .foregroundStyle(Theme.inkMuted)
            }
            Button("Skip") { player.skipQuizQuestion() }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.inkSubtle)
                .padding(.top, 6)
                .accessibilityHint(isNotes ? "Plays on without a note" : "Plays on without answering")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(Self.caption(mode)) \(prompt.title). "
                            + (isNotes ? "Tap Record a note to add one." : "\(Quiz.question) Tap Record a note to answer."))
        .onAppear {
            guard !reduceMotion, !handsFree else { return }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { nudge = true }
        }
    }
}

struct QuizResultsCard: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(NotesStore.self) private var notes

    var body: some View {
        let episodes = QuizExport.episodes(player: player, notes: notes)
        let contents = Quiz.contents(episodes)
        let count = contents.total
        let isNotes = contents.notes > 0 || (count == 0 && player.quizMode.kind == .notes)
        let isTranscribing = count == 0 && QuizExport.isTranscribing(player: player, notes: notes)
        VStack(spacing: 10) {
            Text(Self.countLabel(contents, isNotes: isNotes))
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .tracking(1.2)
                .foregroundStyle(Theme.accent)
            // With nothing said there is nothing ready: Lectern mode said "0 answers" and "Your notes
            // are ready" over "No notes this time."
            Text(contents.answers > 0 ? "How did you do?"
                 : count > 0 || isTranscribing ? "Your notes are ready" : "All done")
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.ink)
                .padding(.bottom, 14)
            if count > 0 {
                ShareLink(item: Quiz.report(episodes, playlist: player.playlistName, date: .now)) {
                    Label(contents.actionTitle, systemImage: "sparkles")
                        .font(.headline)
                        .foregroundStyle(Theme.canvas)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(Theme.accent))
                }
                .accessibilityHint(isNotes ? "Shares the transcript and your notes, so your AI can act on them"
                                   : "Shares the transcript and your answers with a grading prompt")
            } else if isTranscribing {
                // Answers are transcribed on the iPhone; it takes a few seconds.
                ProgressView().tint(Theme.accent)
            } else {
                Text(isNotes ? "No notes this time." : "No answers this time.")
                    .foregroundStyle(Theme.inkMuted)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sensoryFeedback(.success, trigger: count > 0)
    }

    private static func countLabel(_ contents: Quiz.Contents, isNotes: Bool) -> String {
        func plural(_ count: Int, _ noun: String) -> String { count == 1 ? "1 \(noun)" : "\(count) \(noun)s" }
        switch (contents.answers > 0, contents.notes > 0) {
        case (true, true): return plural(contents.answers, "answer") + " · " + plural(contents.notes, "note")
        case (false, true): return plural(contents.notes, "note")
        default: return plural(contents.answers, isNotes ? "note" : "answer")
        }
    }
}

/// What the "with AI" button sends: only the episodes answered in, each with its topics, transcript,
/// and the transcribed answers and notes.
@MainActor
enum QuizExport {
    static func episodes(player: AudioPlayer, notes: NotesStore) -> [Quiz.Episode] {
        // Only answers whose voice note is in this playlist: kept answers can belong to another one.
        let noteIDs = Set(notes.notes.map(\.id))
        let byChapter = Dictionary(grouping: player.quiz.answers.filter { noteIDs.contains($0.noteID) },
                                   by: \.chapterID)
        let answerNotes = Set(player.quiz.answers.map(\.noteID))
        return player.chapters.compactMap { chapter -> Quiz.Episode? in
            // Voice notes recorded on the learner's own, outside a pause: for this episode and the ones answered in.
            let ownNotes = notes.notes.filter { note in
                note.chapterID == chapter.id && !note.entry.isBookmark && !answerNotes.contains(note.id)
            }.compactMap { note in
                Quiz.noteText(note.entry.text, isTranscribing: note.entry.isTranscribing)
                    .map { LearnerNote(moment: note.entry.position, text: $0) }
            }
            let answers = byChapter[chapter.id] ?? []
            let isCurrent = chapter.id == player.currentChapter?.id
            guard !answers.isEmpty || (isCurrent && !ownNotes.isEmpty) else { return nil }
            let topics = isCurrent
                ? player.pauseMarkers
                : pauseTopics(TopicFiles.topics(for: chapter.url), episode: chapter.chapter.displayTitle)
            let cues = TranscriptFiles.cues(for: chapter.url)
            var texts: [Int: String?] = [:]
            var noteTopics = Set<Int>()
            var saidAt: [Int: TimeInterval] = [:]
            // A note dropped since (a spoken "skip") leaves nothing to send.
            for answer in answers {
                guard let note = notes.notes.first(where: { $0.id == answer.noteID }) else { continue }
                texts[answer.topicIndex] = Quiz.noteText(note.entry.text, isTranscribing: note.entry.isTranscribing)
                saidAt[answer.topicIndex] = note.entry.position
                if answer.kind == .notes { noteTopics.insert(answer.topicIndex) }
            }
            let duration = isCurrent ? player.duration : length(of: chapter.url) ?? cues.last?.end ?? 0
            return Quiz.Episode(title: chapter.chapter.displayTitle, topics: topics, cues: cues,
                                duration: duration, answers: texts, notes: noteTopics, saidAt: saidAt,
                                ownNotes: ownNotes)
        }
    }

    /// The topics to pause after; an episode with none is one topic, named after the episode.
    static func pauseTopics(_ topics: [EpisodeMarker], episode: String) -> [EpisodeMarker] {
        Quiz.pauseTopics(topics, episode: episode)
    }

    /// An episode's length from its file, for an episode that isn't playing now.
    private static func length(of url: URL) -> TimeInterval? {
        guard let file = try? AVAudioFile(forReading: url), file.fileFormat.sampleRate > 0 else { return nil }
        return Double(file.length) / file.fileFormat.sampleRate
    }

    /// Whether an answer or note is still being turned into text. A note whose transcription failed
    /// (no text, not transcribing) is not waited for, or the card would spin forever.
    static func isTranscribing(player: AudioPlayer, notes: NotesStore) -> Bool {
        player.quiz.answers.contains { answer in
            notes.notes.contains { $0.id == answer.noteID && $0.entry.text == nil && $0.entry.isTranscribing }
        }
    }
}

/// The button by the speed: after each topic, Recall or Lectern mode (or Off), always hands-free.
struct QuizMenu: View {
    @Environment(AudioPlayer.self) private var player
    @Environment(NotesStore.self) private var notes

    var body: some View {
        let mode = player.quizMode
        Menu {
            Picker("After each chapter", selection: Binding(
                // Always hands-free (Toni, 2026-12-18): voice covers every choice at a pause, so there
                // is no Hands-free switch any more. The mic can still be tapped.
                get: { mode.kind }, set: { player.quizMode = QuizMode(kind: $0, handsFree: true) }
            )) {
                ForEach(QuizMode.Kind.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.inline)
            let episodes = QuizExport.episodes(player: player, notes: notes)
            let contents = Quiz.contents(episodes)
            if contents.total > 0 {
                ShareLink(item: Quiz.report(episodes, playlist: player.playlistName, date: .now)) {
                    Label(contents.actionTitle, systemImage: "sparkles")
                }
            }
            Text("Pauses after each chapter for you to speak: say \u{201C}save\u{201D}, \u{201C}try again\u{201D} or "
                 + "\u{201C}skip\u{201D}. The mic stays on while playing, so it works locked.")
        } label: {
            // The AI sparkles, like the send buttons: muted when off, accent when a mode is on.
            Image(systemName: "sparkles")
                .foregroundStyle(mode == .off ? Theme.inkMuted : Theme.accent)
                .contentTransition(.symbolEffect(.replace))
        }
        .menuActionDismissBehavior(.automatic)
        .sensoryFeedback(.selection, trigger: mode)
        .accessibilityLabel("Pause after chapters")
        .accessibilityValue(mode.label)
    }
}

/// A soft breathing glow behind the dock's mic while a Recall question waits for an answer.
struct QuizMicGlow: View {
    let isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathe = false

    var body: some View {
        Circle()
            .fill(Theme.accent.opacity(isOn ? 0.35 : 0))
            .blur(radius: 14)
            .scaleEffect(isOn ? (breathe ? 1.7 : 1.35) : 1)
            .animation(.easeInOut(duration: 0.3), value: isOn)
            .onChange(of: isOn, initial: true) {
                guard isOn, !reduceMotion else { breathe = false; return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { breathe = true }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
