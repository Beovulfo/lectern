import Foundation
import Testing
@testable import PlayerCore

/// The AI export evals (Evals/ai-export) test what the app really sends: each case's JSON is rendered by
/// `Quiz.report` and must match its fixture. After a prompt change, run with LECTERN_WRITE_FIXTURES=1 to
/// write the fixtures again, then rerun the evals.
private struct EvalTopic: Decodable {
    let title: String
    let start: TimeInterval
    let transcript: String
    let said: String?
    let kind: String
}

/// A voice note recorded outside a pause: "own_notes": [{"at": 70, "text": "…"}].
private struct EvalNote: Decodable {
    let at: TimeInterval // swiftlint:disable:this identifier_name
    let text: String
}

private struct EvalEpisode: Decodable {
    let title: String
    let duration: TimeInterval
    let topics: [EvalTopic]
    let ownNotes: [EvalNote]?

    enum CodingKeys: String, CodingKey {
        case title, duration, topics
        case ownNotes = "own_notes"
    }
}

private struct EvalCase: Decodable {
    let date: String
    let playlist: String?
    let episodes: [EvalEpisode]
}

struct EvalFixtureTests {

    /// Evals/ai-export, found by walking up from this file, so it works from any checkout.
    static let evalsFolder: URL? = {
        var folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while true {
            let candidate = folder.appending(path: "Evals/ai-export")
            if FileManager.default.fileExists(atPath: candidate.appending(path: "cases").path) { return candidate }
            if folder.path == "/" { return nil }
            folder.deleteLastPathComponent()
        }
    }()

    private static func render(_ evalCase: EvalCase) -> String {
        let episodes = evalCase.episodes.map { episode in
            let topics = episode.topics.map { EpisodeMarker(title: $0.title, start: $0.start) }
            let cues = episode.topics.indices.map { index in
                let end = index + 1 < episode.topics.count ? episode.topics[index + 1].start : episode.duration
                return TranscriptCue(start: episode.topics[index].start, end: end, text: episode.topics[index].transcript)
            }
            var answers: [Int: String?] = [:]
            var notes = Set<Int>()
            for (index, topic) in episode.topics.enumerated() where topic.said != nil {
                answers[index] = topic.said
                if topic.kind == "note" { notes.insert(index) }
            }
            return Quiz.Episode(title: episode.title, topics: topics, cues: cues, duration: episode.duration,
                                answers: answers, notes: notes,
                                ownNotes: (episode.ownNotes ?? []).map { LearnerNote(moment: $0.at, text: $0.text) })
        }
        let date = ISO8601DateFormatter().date(from: evalCase.date + "T12:00:00Z")
        return Quiz.report(episodes, playlist: evalCase.playlist, date: date)
    }

    @Test func fixturesMatchWhatTheAppSends() throws {
        let folder = try #require(Self.evalsFolder, "Evals/ai-export/cases should be in the checkout")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.appending(path: "cases").path)
            .filter { $0.hasSuffix(".json") }.sorted()
        let write = ProcessInfo.processInfo.environment["LECTERN_WRITE_FIXTURES"] == "1"
        for name in names {
            let data = try Data(contentsOf: folder.appending(path: "cases/\(name)"))
            let rendered = Self.render(try JSONDecoder().decode(EvalCase.self, from: data))
            let fixture = folder.appending(path: "fixtures/\(name.dropLast(5)).md")
            if write {
                try rendered.write(to: fixture, atomically: true, encoding: .utf8)
            } else {
                let saved = try? String(contentsOf: fixture, encoding: .utf8)
                #expect(saved == rendered, "\(name): fixture is out of date; run with LECTERN_WRITE_FIXTURES=1")
            }
        }
    }
}
