import Testing
@testable import PlayerCore

@Suite("Transcript parsing")
struct TranscriptParserTests {
    @Test func parsesSRT() {
        let srt = """
        1
        00:00:01,000 --> 00:00:04,500
        Welcome to chapter one.

        2
        00:01:02,250 --> 00:01:05,000
        Today: spaced repetition
        and why it works.
        """
        let cues = TranscriptParser.parse(srt)
        #expect(cues.count == 2)
        #expect(cues[1].start == 62.25)
        #expect(cues[1].text == "Today: spaced repetition and why it works.")
    }

    @Test func parsesWebVTTWithSettings() {
        let vtt = "WEBVTT\n\n00:05.000 --> 00:07.000 align:start\nHello\n"
        let cues = TranscriptParser.parse(vtt)
        #expect(cues == [TranscriptCue(start: 5, end: 7, text: "Hello")])
    }

    @Test func rejectsBadTimestamps() {
        #expect(TranscriptParser.parseTimestamp("abc") == nil)
        #expect(TranscriptParser.parseTimestamp("01:02:03.5") == 3723.5)
    }
}
