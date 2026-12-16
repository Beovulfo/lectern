import PlayerCore
import SwiftUI

/// After a topic, in the transcript card: "Your turn" (Quiz me) or "Any notes?" (Notes) while the
/// player waits, and one "with AI" button after the last topic. Minimal on purpose: the dock's mic
/// does the rest.
struct QuizTurnCard: View {
    let prompt: QuizSession.Prompt
    let mode: QuizMode
    private var handsFree: Bool { mode.opensMic }
    private var isNotes: Bool { mode.kind == .notes }

    static func caption(_ mode: QuizMode) -> String { mode.kind == .notes ? "Any notes?" : "Your turn" }
    static let notesQuestion = "Anything to note, ask or review later?"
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
            Button("Skip") { player.play() }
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
        let count = Quiz.answerCount(episodes)
        let isNotes = player.quizMode.kind == .notes
        let noun = isNotes ? "note" : "answer"
        VStack(spacing: 10) {
            Text(count == 1 ? "1 \(noun)" : "\(count) \(noun)s")
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .tracking(1.2)
                .foregroundStyle(Theme.accent)
            Text(isNotes ? "Your notes are ready" : "How did you do?")
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.ink)
                .padding(.bottom, 14)
            if count > 0 {
                ShareLink(item: Quiz.report(episodes, kind: isNotes ? .notes : .quiz, playlist: player.playlistName)) {
                    Label(isNotes ? "Send my notes to AI" : "Check my answers with AI", systemImage: "sparkles")
                        .font(.headline)
                        .foregroundStyle(Theme.canvas)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(Theme.accent))
                }
                .accessibilityHint(isNotes ? "Shares the transcript and your notes, so your AI can act on them"
                                   : "Shares the transcript and your answers with a grading prompt")
            } else {
                // Answers are transcribed on the iPhone; it takes a few seconds.
                ProgressView().tint(Theme.accent)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sensoryFeedback(.success, trigger: count > 0)
    }
}

/// What "Check my answers with AI" sends: only the episodes answered in, each with its topics,
/// transcript and the transcribed answers.
@MainActor
enum QuizExport {
    static func episodes(player: AudioPlayer, notes: NotesStore) -> [Quiz.Episode] {
        let byChapter = Dictionary(grouping: player.quiz.answers, by: \.chapterID)
        return player.chapters.compactMap { chapter -> Quiz.Episode? in
            guard let answers = byChapter[chapter.id] else { return nil }
            let topics = chapter.id == player.currentChapter?.id ? player.markers : TopicFiles.topics(for: chapter.url)
            let cues = TranscriptFiles.cues(for: chapter.url)
            var texts: [Int: String?] = [:]
            for answer in answers {
                texts[answer.topicIndex] = notes.notes.first { $0.id == answer.noteID }?.entry.text
            }
            let duration = chapter.id == player.currentChapter?.id ? player.duration : (cues.last?.end ?? 0)
            return Quiz.Episode(title: chapter.chapter.displayTitle, topics: topics, cues: cues,
                                duration: duration, answers: texts)
        }
    }
}

/// The button by the speed: after each topic, Quiz me or Notes (or Off), and Hands-free.
struct QuizMenu: View {
    @Environment(AudioPlayer.self) private var player

    var body: some View {
        let mode = player.quizMode
        Menu {
            Picker("After each topic", selection: Binding(
                get: { mode.kind }, set: { player.quizMode = QuizMode(kind: $0, handsFree: mode.opensMic) }
            )) {
                ForEach(QuizMode.Kind.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.inline)
            Toggle("Hands-free", systemImage: "airpods", isOn: Binding(
                get: { mode.opensMic }, set: { player.quizMode = QuizMode(kind: mode.kind, handsFree: $0) }
            ))
            .disabled(mode.kind == .off)
            Text("Stops after each topic. Quiz me asks what you learned; Notes lets you add a note or a request "
                 + "for your AI. Hands-free opens the mic by itself.")
        } label: {
            Image(systemName: Self.symbol(mode))
                .foregroundStyle(mode == .off ? Theme.inkMuted : Theme.accent)
        }
        .menuActionDismissBehavior(.automatic)
        .sensoryFeedback(.selection, trigger: mode)
        .accessibilityLabel("Pause after topics")
        .accessibilityValue(mode.label)
    }

    private static func symbol(_ mode: QuizMode) -> String {
        switch mode.kind {
        case .off: "questionmark.bubble"
        case .quiz: "questionmark.bubble.fill"
        case .notes: "text.bubble.fill"
        }
    }
}

/// A soft breathing glow behind the dock's mic while a Quiz me question waits for an answer.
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
