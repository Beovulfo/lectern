import Testing
@testable import PlayerCore

struct TranscriptBuilderTests {
    @Test func spreadsWordsOverAPhraseByLength() {
        let words = TranscriptBuilder.words(in: "ab cd", from: 10, to: 12)
        #expect(words == [TimedWord(text: "ab", start: 10, end: 11), TimedWord(text: "cd", start: 11, end: 12)])
        #expect(TranscriptBuilder.words(in: "  ", from: 0, to: 1).isEmpty)
    }

    @Test func breaksLinesAtLengthPausesAndSentences() {
        let words = [
            TimedWord(text: "Memory", start: 0, end: 0.5),
            TimedWord(text: "fades.", start: 0.5, end: 1),
            TimedWord(text: "Review", start: 1, end: 1.5),
            TimedWord(text: "it", start: 4, end: 4.2),
            TimedWord(text: "often", start: 4.2, end: 4.6)
        ]
        let cues = TranscriptBuilder.cues(from: words, maxCharacters: 20)
        #expect(cues.map(\.text) == ["Memory fades.", "Review", "it often"])
        #expect(cues[0].start == 0 && cues[0].end == 1)
        #expect(TranscriptBuilder.cues(from: words, maxCharacters: 12).first?.text == "Memory")
    }

    @Test func currentLineHoldsThroughPauses() {
        let cues = [TranscriptCue(start: 1, end: 2, text: "a"), TranscriptCue(start: 5, end: 6, text: "b")]
        #expect(TranscriptBuilder.index(in: cues, at: 0.5) == nil)
        #expect(TranscriptBuilder.index(in: cues, at: 3) == 0)
        #expect(TranscriptBuilder.index(in: cues, at: 5) == 1)
    }

    @Test func webVTTRoundTripsThroughTheParser() {
        let cues = [TranscriptCue(start: 1.25, end: 3723.5, text: "Hello there")]
        let vtt = TranscriptBuilder.webVTT(cues)
        #expect(vtt == "WEBVTT\n\n00:00:01.250 --> 01:02:03.500\nHello there\n")
        #expect(TranscriptParser.parse(vtt) == cues)
    }

    @Test func notesThatLecternMadeIt() {
        let cues = [TranscriptCue(start: 0, end: 2, text: "Hola")]
        let vtt = TranscriptBuilder.webVTT(cues, language: "es-ES")
        #expect(vtt.hasPrefix("WEBVTT\n\nNOTE Transcribed by Lectern on iPhone, es-ES\n\n"))
        #expect(TranscriptParser.parse(vtt) == cues)
        #expect(TranscriptBuilder.isMadeByLectern(vtt))
        #expect(!TranscriptBuilder.isMadeByLectern(TranscriptBuilder.webVTT(cues)))
    }
}
