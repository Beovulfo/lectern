import Foundation

/// Apple's public podcast directory (the iTunes Search API): no account or key, and it returns each show's feed.
public enum PodcastDirectory {
    /// Shows matching a name, from the store of `country` (a two-letter region code such as "es").
    public static func searchURL(term: String, country: String?) -> URL {
        var components = URLComponents(string: "https://itunes.apple.com/search")!
        components.queryItems = [
            URLQueryItem(name: "media", value: "podcast"),
            URLQueryItem(name: "entity", value: "podcast"),
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "limit", value: "30"),
        ]
        if let country, country.count == 2 {
            components.queryItems?.append(URLQueryItem(name: "country", value: country.lowercased()))
        }
        return components.url!
    }

    /// One show by its Apple Podcasts id.
    public static func lookupURL(id: Int) -> URL {
        var components = URLComponents(string: "https://itunes.apple.com/lookup")!
        components.queryItems = [URLQueryItem(name: "id", value: String(id)), URLQueryItem(name: "entity", value: "podcast")]
        return components.url!
    }

    /// The shows in a search or lookup answer, leaving out any without a public feed.
    public static func results(from data: Data) throws -> [PodcastSearchResult] {
        try JSONDecoder().decode(Response.self, from: data).results.filter { $0.feedURL != nil }
    }

    private struct Response: Decodable {
        let results: [PodcastSearchResult]
    }
}

/// A show found in the directory.
public struct PodcastSearchResult: Decodable, Identifiable, Hashable, Sendable {
    public let id: Int
    public let title: String
    public let author: String?
    public let feedURL: URL?
    public let artworkURL: URL?
    public let episodeCount: Int?

    enum CodingKeys: String, CodingKey {
        case id = "collectionId"
        case title = "collectionName"
        case author = "artistName"
        case feedURL = "feedUrl"
        case artwork600 = "artworkUrl600"
        case artwork100 = "artworkUrl100"
        case episodeCount = "trackCount"
    }

    public init(id: Int, title: String, author: String?, feedURL: URL?, artworkURL: URL?, episodeCount: Int?) {
        self.id = id
        self.title = title
        self.author = author
        self.feedURL = feedURL
        self.artworkURL = artworkURL
        self.episodeCount = episodeCount
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? "Podcast"
        author = try container.decodeIfPresent(String.self, forKey: .author)
        let feed: String? = try? container.decodeIfPresent(String.self, forKey: .feedURL)
        feedURL = feed.flatMap { URL(string: $0) }
        let large: String? = try? container.decodeIfPresent(String.self, forKey: .artwork600)
        let small: String? = try? container.decodeIfPresent(String.self, forKey: .artwork100)
        artworkURL = (large ?? small).flatMap { URL(string: $0) }
        let count: Int? = try? container.decodeIfPresent(Int.self, forKey: .episodeCount)
        episodeCount = count
    }
}
