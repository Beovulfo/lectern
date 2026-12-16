import PlayerCore
import SwiftUI

/// Quiz me, in the transcript card: "Your turn" while the player waits for an answer, and
/// "Check my answers with AI" after the last topic. Minimal on purpose: the dock's mic does the rest.
struct QuizTurnCard: View {
    let prompt: QuizSession.Prompt
    let handsFree: Bool
    @Environment(AudioPlayer.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var nudge = false

    var body: some View {
        VStack(spacing: 10) {
            Text("Your turn")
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
            Text(Quiz.question)
                .font(.body)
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
                .accessibilityHint("Plays on without answering")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Your turn: \(prompt.title). \(Quiz.question) Tap Record a note to answer.")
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
        VStack(spacing: 10) {
            Text(count == 1 ? "1 answer" : "\(count) answers")
                .font(.caption.weight(.bold))
                .textCase(.uppercase)
                .tracking(1.2)
                .foregroundStyle(Theme.accent)
            Text("How did you do?")
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.ink)
                .padding(.bottom, 14)
            if count > 0 {
                ShareLink(item: Quiz.report(episodes)) {
                    Label("Check my answers with AI", systemImage: "sparkles")
                        .font(.headline)
                        .foregroundStyle(Theme.canvas)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 14)
                        .background(Capsule().fill(Theme.accent))
                }
                .accessibilityHint("Shares the transcript and your answers with a grading prompt")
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

/// The Quiz me button by the speed: Off, After each topic, or Hands-free.
struct QuizMenu: View {
    @Environment(AudioPlayer.self) private var player

    var body: some View {
        Menu {
            Picker("Quiz me", selection: Binding(get: { player.quizMode }, set: { player.quizMode = $0 })) {
                ForEach(QuizMode.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.inline)
            Text("Stops after each topic so you can say what you learned. Hands-free opens the mic by itself.")
        } label: {
            Image(systemName: player.quizMode == .off ? "questionmark.bubble" : "questionmark.bubble.fill")
                .foregroundStyle(player.quizMode == .off ? Theme.inkMuted : Theme.accent)
        }
        .menuActionDismissBehavior(.automatic)
        .sensoryFeedback(.selection, trigger: player.quizMode)
        .accessibilityLabel("Quiz me")
        .accessibilityValue(player.quizMode.label)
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
