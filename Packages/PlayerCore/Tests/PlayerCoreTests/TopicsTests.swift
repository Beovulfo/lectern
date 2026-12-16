import Foundation
import Testing
@testable import PlayerCore

struct TopicFileTests {
    @Test func sidecarSitsNextToTheEpisode() {
        let url = URL(filePath: "/Study/2025-03-14 How memory works.mp3")
        #expect(TopicFile.sidecarURL(forEpisodeAt: url).lastPathComponent == "2025-03-14 How memory works.chapters.vtt")
    }

    @Test func readsWebVTT() {
        let vtt = """
        WEBVTT

        1
        00:00:00.000 --> 00:01:39.000
        Why cramming feels good

        00:01:39.000 --> 00:04:10.000
        Blocked vs interleaved
        """
        #expect(TopicFile.parse(vtt) == [
            EpisodeMarker(title: "Why cramming feels good", start: 0),
            EpisodeMarker(title: "Blocked vs interleaved", start: 99),
        ])
    }

    @Test func ignoresCodeFencesAroundAnAIAnswer() {
        let answer = "```vtt\nWEBVTT\n\n00:00.000 --> 01:00.000\nIntro\n\n01:00.000 --> 02:00.000\nMain idea\n```"
        #expect(TopicFile.parse(answer).map(\.title) == ["Intro", "Main idea"])
    }

    @Test func readsPlainListsTheWayAIAppsWriteThem() {
        let list = """
        Here are the topics:
        1. 00:00 – **Why cramming feels good**
        2. [01:39] Blocked vs interleaved
        - 4:10 | The classic study
        1:02:05 "Wrap-up"
        """
        #expect(TopicFile.parse(list) == [
            EpisodeMarker(title: "Why cramming feels good", start: 0),
            EpisodeMarker(title: "Blocked vs interleaved", start: 99),
            EpisodeMarker(title: "The classic study", start: 250),
            EpisodeMarker(title: "Wrap-up", start: 3725),
        ])
    }

    @Test func oneTopicIsNoTopics() {
        #expect(TopicFile.parse("00:00 Everything").isEmpty)
        #expect(TopicFile.parse("No times here at all").isEmpty)
    }

    @Test func readsPodcastJSONChaptersWithoutLinkOnlyOnes() throws {
        let json = """
        {"version":"1.2.0","chapters":[
          {"startTime":0,"title":"Intro"},
          {"startTime":42.5,"title":"Sponsor link","toc":false},
          {"startTime":99,"title":"Main idea","img":"https://example.com/a.jpg"}
        ]}
        """
        #expect(TopicFile.parseJSONChapters(Data(json.utf8)) == [
            EpisodeMarker(title: "Intro", start: 0),
            EpisodeMarker(title: "Main idea", start: 99),
        ])
        #expect(TopicFile.parseJSONChapters(Data("not json".utf8)).isEmpty)
    }

    @Test func writesWebVTTThatReadsBack() {
        let topics = [EpisodeMarker(title: "Intro", start: 0), EpisodeMarker(title: "Main idea", start: 99)]
        let vtt = TopicFile.webVTT(topics, duration: 600)
        #expect(vtt.hasPrefix("WEBVTT\n"))
        #expect(vtt.contains("00:01:39.000 --> 00:10:00.000\nMain idea"))
        #expect(TopicFile.parse(vtt) == topics)
    }
}

struct TopicNavigationTests {
    let topics = [
        EpisodeMarker(title: "A", start: 0),
        EpisodeMarker(title: "B", start: 100),
        EpisodeMarker(title: "C", start: 250),
    ]

    @Test func knowsWhereYouAre() throws {
        let position = try #require(TopicNavigation.position(in: topics, at: 160, duration: 400))
        #expect(position.index == 1)
        #expect(position.end == 250)
        #expect(position.timeLeft(at: 160) == 90)
        #expect(abs(position.fraction(at: 160) - 0.4) < 0.0001)
        #expect(TopicNavigation.position(in: topics, at: 300, duration: 400)?.end == 400)
    }

    @Test func replayGoesToTheTopicStartOrTheOneBefore() {
        #expect(TopicNavigation.replayTarget(in: topics, at: 160) == 100)
        #expect(TopicNavigation.replayTarget(in: topics, at: 101) == 0)
        #expect(TopicNavigation.replayTarget(in: topics, at: 1) == 0)
    }

    @Test func nextGoesToTheNextTopic() {
        #expect(TopicNavigation.nextTarget(in: topics, at: 160) == 250)
        #expect(TopicNavigation.nextTarget(in: topics, at: 260) == nil)
    }
}

struct TopicPromptTests {
    @Test func includesTheTimedTranscript() {
        let cues = [TranscriptCue(start: 0, end: 5, text: "Hello."), TranscriptCue(start: 3725, end: 3730, text: "Bye.")]
        let text = TopicPrompt.text(episodeTitle: "Memory", cues: cues)
        #expect(text.hasPrefix("Split this podcast transcript"))
        #expect(text.contains("Episode: Memory"))
        #expect(text.contains("[0:00] Hello.\n[1:02:05] Bye."))
    }

    @Test func theExampleInThePromptIsReadable() {
        #expect(TopicFile.parse(TopicPrompt.instructions).count == 2)
    }
}
