import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// A podcast read from its RSS feed: the show and its episodes, newest first as the feed lists them.
public struct PodcastFeed: Equatable, Sendable {
    public var title: String
    public var author: String?
    public var artworkURL: URL?
    public var episodes: [PodcastEpisode]
    /// Where the feed was read from, kept with downloads so "Check for new episodes" can read it again.
    public var feedURL: URL?

    public init(title: String, author: String? = nil, artworkURL: URL? = nil, episodes: [PodcastEpisode],
                feedURL: URL? = nil) {
        self.title = title
        self.author = author
        self.artworkURL = artworkURL
        self.episodes = episodes
        self.feedURL = feedURL
    }

    /// A one-episode "feed" for a link straight to an audio file.
    public static func single(audio url: URL, mimeType: String? = nil) -> PodcastFeed {
        let name = url.deletingPathExtension().lastPathComponent.removingPercentEncoding
            ?? url.deletingPathExtension().lastPathComponent
        let episode = PodcastEpisode(id: url.absoluteString, title: name, audioURL: url, audioType: mimeType)
        return PodcastFeed(title: name, episodes: [episode])
    }
}

/// One episode in a feed, with its audio file and, when the feed has one, a timed transcript.
public struct PodcastEpisode: Identifiable, Equatable, Sendable {
    public let id: String
    public var title: String
    public var published: Date?
    public var duration: TimeInterval?
    public var audioURL: URL
    public var audioType: String?
    public var transcript: TranscriptLink?
    /// `<podcast:chapters>`: the episode's topics as JSON, saved next to the audio as topic anchors.
    public var chaptersURL: URL?
    /// The audio file's size as the feed states it, when it does (0 and junk values are left out).
    public var byteCount: Int64?

    public init(id: String, title: String, published: Date? = nil, duration: TimeInterval? = nil,
                audioURL: URL, audioType: String? = nil, transcript: TranscriptLink? = nil,
                chaptersURL: URL? = nil) {
        self.id = id
        self.title = title
        self.published = published
        self.duration = duration
        self.audioURL = audioURL
        self.audioType = audioType
        self.transcript = transcript
        self.chaptersURL = chaptersURL
    }

    /// Size of the audio as the feed states it; feeds that leave it out or put 0 there give nil.
    public func withByteCount(_ text: String?) -> PodcastEpisode {
        var copy = self
        if let text, let value = Int64(text.trimmingCharacters(in: .whitespaces)), value > 10_000 {
            copy.byteCount = value
        }
        return copy
    }

    /// The file name to save the audio as, e.g. "2025-03-14 How memory works.mp3".
    public var audioFileName: String {
        EpisodeFileName.base(title: title, published: published) + "." + EpisodeFileName.audioExtension(
            url: audioURL, mimeType: audioType)
    }

    /// False for formats the iPhone can't play, such as Ogg and Opus.
    public var isPlayable: Bool {
        ChapterList.isAudioFile(audioFileName)
    }

    /// The transcript's sidecar name next to the audio, e.g. "2025-03-14 How memory works.vtt".
    public var transcriptFileName: String? {
        transcript.map { EpisodeFileName.base(title: title, published: published) + "." + $0.fileExtension }
    }

    /// The topics' sidecar name next to the audio, e.g. "2025-03-14 How memory works.chapters.vtt".
    public var chaptersFileName: String? {
        chaptersURL.map { _ in EpisodeFileName.base(title: title, published: published) + ".chapters.vtt" }
    }
}

/// A `<podcast:transcript>` Lectern can show: WebVTT or SubRip.
public struct TranscriptLink: Equatable, Sendable {
    public let url: URL
    /// "vtt" or "srt".
    public let fileExtension: String

    /// The kind of transcript a feed's type and URL describe; nil for ones Lectern doesn't read (HTML, JSON).
    public static func make(url: URL, type: String?) -> TranscriptLink? {
        let type = (type ?? "").lowercased()
        let ext = url.pathExtension.lowercased()
        if type.contains("vtt") || (type.isEmpty && ext == "vtt") { return TranscriptLink(url: url, fileExtension: "vtt") }
        if type.contains("srt") || type.contains("subrip") || (type.isEmpty && ext == "srt") {
            return TranscriptLink(url: url, fileExtension: "srt")
        }
        return nil
    }
}

/// Reads RSS podcast feeds (Apple's and the Podcasting 2.0 tags Lectern uses).
public enum PodcastFeedParser {
    public enum ParseError: LocalizedError, Equatable {
        case notAFeed

        public var errorDescription: String? { "This link isn't a podcast feed." }
    }

    public static func parse(_ data: Data, feedURL: URL? = nil) throws -> PodcastFeed {
        let delegate = FeedDelegate(baseURL: feedURL)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false
        let parsed = parser.parse()
        guard delegate.sawChannel, parsed || !delegate.episodes.isEmpty else { throw ParseError.notAFeed }
        return PodcastFeed(
            title: delegate.title.isEmpty ? (feedURL?.host ?? "Podcast") : delegate.title,
            author: delegate.author,
            artworkURL: delegate.artwork,
            episodes: delegate.episodes,
            feedURL: feedURL
        )
    }

    /// True when the start of a download looks like an RSS or Atom feed rather than a web page.
    public static func looksLikeFeed(_ data: Data) -> Bool {
        let start = data.prefix(2048)
        let head = (String(bytes: start, encoding: .utf8) ?? String(bytes: start, encoding: .isoLatin1) ?? "").lowercased()
        return head.contains("<rss") || head.contains("<feed") || (head.contains("<?xml") && !head.contains("<html"))
    }
}

/// Collects the channel and its items while `XMLParser` walks the feed.
private final class FeedDelegate: NSObject, XMLParserDelegate {
    let baseURL: URL?
    var sawChannel = false
    var title = ""
    var author: String?
    var artwork: URL?
    var episodes: [PodcastEpisode] = []

    private var path: [String] = []
    private var text = ""
    private var item: ItemDraft?
    private let dates = FeedDate()

    private struct ItemDraft {
        var title = ""
        var guid: String?
        var published: Date?
        var duration: TimeInterval?
        var audioURL: URL?
        var audioType: String?
        var audioLength: String?
        var transcripts: [TranscriptLink] = []
        var chapters: URL?
    }

    init(baseURL: URL?) {
        self.baseURL = baseURL
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        path.append(name)
        text = ""
        switch name {
        case "channel":
            sawChannel = true
        case "item":
            item = ItemDraft()
        case "enclosure" where item != nil:
            if let link = attributes["url"].flatMap(resolve), item?.audioURL == nil {
                item?.audioURL = link
                item?.audioType = attributes["type"]
                item?.audioLength = attributes["length"]
            }
        case "podcast:transcript", "podcast:chapters":
            if item != nil { addLink(name, attributes: attributes) }
        case "itunes:image" where item == nil:
            if let link = attributes["href"].flatMap(resolve) { artwork = link }
        default:
            break
        }
    }

    /// An episode's `<podcast:transcript>` or `<podcast:chapters>`.
    private func addLink(_ name: String, attributes: [String: String]) {
        guard let link = attributes["url"].flatMap(resolve) else { return }
        let type = (attributes["type"] ?? "").lowercased()
        if name == "podcast:chapters" {
            // Only the JSON chapters format exists for this tag; accept a missing type too.
            if type.isEmpty || type.contains("json") { item?.chapters = link }
        } else if let transcript = TranscriptLink.make(url: link, type: attributes["type"]) {
            item?.transcripts.append(transcript)
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        text += String(bytes: CDATABlock, encoding: .utf8) ?? String(bytes: CDATABlock, encoding: .isoLatin1) ?? ""
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parent = path.count >= 2 ? path[path.count - 2] : ""
        if item != nil {
            endItemElement(name, value: value, parent: parent)
        } else if parent == "channel" {
            switch name {
            case "title": title = value
            case "itunes:author": author = value.isEmpty ? nil : value
            default: break
            }
        } else if name == "url", parent == "image", artwork == nil {
            artwork = resolve(value)
        }
        path.removeLast()
        text = ""
    }

    private func endItemElement(_ name: String, value: String, parent: String) {
        switch name {
        case "title" where parent == "item": item?.title = value
        case "guid": item?.guid = value
        case "pubDate": item?.published = dates.parse(value)
        case "itunes:duration": item?.duration = EpisodeDuration.parse(value)
        case "item": finishItem()
        default: break
        }
    }

    private func finishItem() {
        defer { item = nil }
        guard let draft = item, let audio = draft.audioURL else { return }
        // A VTT is preferred: it is what Lectern writes itself.
        let transcript = draft.transcripts.first { $0.fileExtension == "vtt" } ?? draft.transcripts.first
        episodes.append(PodcastEpisode(
            id: draft.guid.flatMap { $0.isEmpty ? nil : $0 } ?? audio.absoluteString,
            title: draft.title.isEmpty ? audio.deletingPathExtension().lastPathComponent : draft.title,
            published: draft.published,
            duration: draft.duration,
            audioURL: audio,
            audioType: draft.audioType,
            transcript: transcript,
            chaptersURL: draft.chapters
        ).withByteCount(draft.audioLength))
    }

    private func resolve(_ string: String) -> URL? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let url = URL(string: trimmed, relativeTo: baseURL)?.absoluteURL
            ?? trimmed.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed).flatMap { URL(string: $0) }
        guard let scheme = url?.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return nil }
        return url
    }
}

/// Feed dates: RFC 822 as RSS asks for, plus the variants feeds use in practice.
final class FeedDate {
    private let formatters: [DateFormatter]

    init() {
        let formats = [
            "EEE, d MMM yyyy HH:mm:ss Z", "EEE, d MMM yyyy HH:mm:ss zzz", "EEE, d MMM yyyy HH:mm Z",
            "EEE, d MMM yyyy HH:mm zzz", "d MMM yyyy HH:mm:ss Z", "d MMM yyyy HH:mm:ss zzz",
            "EEE, d MMM yyyy", "yyyy-MM-dd'T'HH:mm:ssZ", "yyyy-MM-dd",
        ]
        formatters = formats.map { format in
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: "UTC")
            formatter.dateFormat = format
            return formatter
        }
    }

    func parse(_ text: String) -> Date? {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        for formatter in formatters {
            if let date = formatter.date(from: cleaned) { return date }
        }
        return nil
    }
}

/// `<itunes:duration>`: seconds ("2712"), "MM:SS" or "HH:MM:SS".
public enum EpisodeDuration {
    public static func parse(_ text: String) -> TimeInterval? {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard (1...3).contains(parts.count) else { return nil }
        var total: TimeInterval = 0
        for part in parts {
            guard let value = Double(part), value >= 0 else { return nil }
            total = total * 60 + value
        }
        return total > 0 ? total : nil
    }
}
