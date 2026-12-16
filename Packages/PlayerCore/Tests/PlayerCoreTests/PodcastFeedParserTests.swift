import Foundation
import Testing
@testable import PlayerCore

@Suite("Podcast feeds")
struct PodcastFeedParserTests {
    static let feed = """
    <?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd"
         xmlns:podcast="https://podcastindex.org/namespace/1.0">
      <channel>
        <title>How to Be a Better Human</title>
        <itunes:author>TED</itunes:author>
        <itunes:image href="https://img.example.com/show.jpg"/>
        <image><url>https://img.example.com/old.jpg</url><title>Not the show title</title></image>
        <item>
          <title><![CDATA[Why we forget & how to remember]]></title>
          <guid isPermaLink="false">ep-2</guid>
          <pubDate>Thu, 14 Mar 2024 08:00:00 +0000</pubDate>
          <itunes:duration>45:10</itunes:duration>
          <enclosure url="https://cdn.example.com/ep2.mp3?src=rss" type="audio/mpeg" length="123"/>
          <podcast:transcript url="https://cdn.example.com/ep2.html" type="text/html"/>
          <podcast:transcript url="https://cdn.example.com/ep2.srt" type="application/x-subrip"/>
          <podcast:transcript url="https://cdn.example.com/ep2.vtt" type="text/vtt"/>
        </item>
        <item>
          <title>Trailer</title>
          <pubDate>Mon, 4 Mar 2024 08:00 GMT</pubDate>
          <itunes:duration>95</itunes:duration>
          <enclosure url="/media/trailer.m4a" type="audio/x-m4a"/>
        </item>
        <item><title>No audio, left out</title></item>
      </channel>
    </rss>
    """

    @Test func readsShowAndEpisodes() throws {
        let parsed = try PodcastFeedParser.parse(Data(Self.feed.utf8), feedURL: URL(string: "https://feeds.example.com/rss"))
        #expect(parsed.title == "How to Be a Better Human")
        #expect(parsed.author == "TED")
        #expect(parsed.artworkURL?.absoluteString == "https://img.example.com/show.jpg")
        #expect(parsed.episodes.count == 2)

        let first = parsed.episodes[0]
        #expect(first.id == "ep-2")
        #expect(first.title == "Why we forget & how to remember")
        #expect(first.duration == 2710)
        #expect(first.transcript?.fileExtension == "vtt")
        #expect(first.audioFileName == "2024-03-14 Why we forget & how to remember.mp3")
        #expect(first.transcriptFileName == "2024-03-14 Why we forget & how to remember.vtt")

        let trailer = parsed.episodes[1]
        #expect(trailer.audioURL.absoluteString == "https://feeds.example.com/media/trailer.m4a")
        #expect(trailer.published != nil)
        #expect(trailer.duration == 95)
        #expect(trailer.transcript == nil)
        #expect(trailer.audioFileName == "2024-03-04 Trailer.m4a")
    }

    @Test func webPageIsNotAFeed() {
        let html = Data("<!doctype html><html><head><title>x</title></head></html>".utf8)
        #expect(!PodcastFeedParser.looksLikeFeed(html))
        #expect(PodcastFeedParser.looksLikeFeed(Data(Self.feed.utf8)))
        #expect(throws: PodcastFeedParser.ParseError.notAFeed) { try PodcastFeedParser.parse(html) }
    }

    @Test(arguments: [("2712", 2712.0), ("1:02:03", 3723.0), ("45:10", 2710.0)])
    func durations(text: String, seconds: Double) {
        #expect(EpisodeDuration.parse(text) == seconds)
    }

    @Test func badDurations() {
        #expect(EpisodeDuration.parse("") == nil)
        #expect(EpisodeDuration.parse("about an hour") == nil)
    }
}
