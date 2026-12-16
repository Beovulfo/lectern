import Foundation
import Testing
@testable import PlayerCore

@Suite("Podcast links")
struct PodcastLinkTests {
    @Test func appleLinkWithStorefrontAndLanguage() {
        let link = PodcastLink.classify("https://podcasts.apple.com/es/podcast/how-to-be-a-better-human/id1544098624?l=en-GB")
        #expect(link == .applePodcast(id: 1_544_098_624))
    }

    @Test func appleEpisodeLinkUsesTheShow() {
        let link = PodcastLink.classify("https://podcasts.apple.com/us/podcast/some-show/id123456?i=1000654321")
        #expect(link == .applePodcast(id: 123_456))
    }

    @Test func overcastItunesLink() {
        #expect(PodcastLink.classify("https://overcast.fm/itunes1544098624") == .applePodcast(id: 1_544_098_624))
    }

    @Test(arguments: [
        ("https://open.spotify.com/show/abc", "Spotify"),
        ("https://www.youtube.com/watch?v=x", "YouTube"),
        ("https://youtu.be/x", "YouTube"),
        ("https://www.audible.es/pd/x", "Audible"),
    ])
    func appsThatKeepDownloads(link: String, service: String) {
        #expect(PodcastLink.classify(link) == .unsupported(service: service))
    }

    @Test func audioFileLink() {
        let url = URL(string: "https://cdn.example.com/ep/01.mp3?x=1")!
        #expect(PodcastLink.classify(url.absoluteString) == .audioFile(url))
    }

    @Test func namesAreSearches() {
        #expect(PodcastLink.classify("  huberman lab ") == .search("huberman lab"))
        #expect(PodcastLink.classify("TED") == .search("TED"))
        #expect(PodcastLink.classify("") == .empty)
    }

    @Test func feedSchemesAndBareDomains() {
        #expect(PodcastLink.classify("feed://example.com/rss") == .web(URL(string: "https://example.com/rss")!))
        #expect(PodcastLink.classify("example.com/podcast") == .web(URL(string: "https://example.com/podcast")!))
    }

    @Test func secureUpgradesPlainHTTP() {
        #expect(PodcastLink.secure(URL(string: "http://a.com/f.mp3")!).absoluteString == "https://a.com/f.mp3")
        #expect(PodcastLink.secure(URL(string: "https://a.com/f")!).absoluteString == "https://a.com/f")
    }
}

@Suite("Feed discovery")
struct FeedDiscoveryTests {
    @Test func findsAlternateFeedsInAPage() {
        let html = """
        <html><head><link rel="stylesheet" href="/s.css">
        <LINK rel='alternate' type='application/rss+xml' title='Feed' href='/feed.xml?a=1&amp;b=2'>
        <link type="application/atom+xml" rel="alternate" href="https://other.com/atom"/>
        </head></html>
        """
        let links = FeedDiscovery.feedLinks(inHTML: html, pageURL: URL(string: "https://show.com/about")!)
        #expect(links.map(\.absoluteString) == ["https://show.com/feed.xml?a=1&b=2", "https://other.com/atom"])
    }
}

@Suite("Podcast directory")
struct PodcastDirectoryTests {
    @Test func decodesSearchResultsWithFeeds() throws {
        let json = """
        {"resultCount":2,"results":[
          {"collectionId":1544098624,"collectionName":"How to Be a Better Human","artistName":"TED",
           "feedUrl":"https://feeds.example.com/better","artworkUrl600":"https://img.example.com/600.jpg","trackCount":120},
          {"collectionId":2,"collectionName":"No feed"}
        ]}
        """
        let results = try PodcastDirectory.results(from: Data(json.utf8))
        #expect(results.count == 1)
        #expect(results[0].id == 1_544_098_624)
        #expect(results[0].feedURL?.absoluteString == "https://feeds.example.com/better")
        #expect(results[0].episodeCount == 120)
    }

    @Test func searchURLCarriesTermAndCountry() {
        let url = PodcastDirectory.searchURL(term: "better human", country: "ES").absoluteString
        #expect(url.contains("term=better%20human"))
        #expect(url.contains("country=es"))
        #expect(url.contains("media=podcast"))
    }
}

@Suite("Episode file names")
struct EpisodeFileNameTests {
    @Test func datedAndCleaned() {
        let date = Date(timeIntervalSince1970: 1_710_374_400)  // 2024-03-14 UTC
        #expect(EpisodeFileName.base(title: "Why: we/forget?  ", published: date) == "2024-03-14 Why we forget")
        #expect(EpisodeFileName.base(title: "Plain", published: nil) == "Plain")
    }

    @Test func extensionFromLinkOrType() {
        let page = URL(string: "https://x.com/download?id=3")!
        #expect(EpisodeFileName.audioExtension(url: URL(string: "https://x.com/a.M4A")!, mimeType: nil) == "m4a")
        #expect(EpisodeFileName.audioExtension(url: page, mimeType: "audio/x-m4a") == "m4a")
        #expect(EpisodeFileName.audioExtension(url: page, mimeType: "audio/mpeg") == "mp3")
    }
}

@Suite("Show folders in a playlist")
struct ShowFolderTests {
    @Test func anotherShowGetsItsOwnSection() {
        #expect(EpisodeFileName.showFolder(title: "TED Talks Daily", inPlaylistFolderNamed: "Study") == "TED Talks Daily")
    }

    @Test func theSameShowGoesIntoThePlaylistFolder() {
        #expect(EpisodeFileName.showFolder(title: "How to Be a Better Human",
                                           inPlaylistFolderNamed: "how to be a better human") == nil)
    }
}
