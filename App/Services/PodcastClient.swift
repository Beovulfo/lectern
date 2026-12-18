import Foundation
import PlayerCore

/// The only part of Lectern that goes online, and only when you search for a podcast or add one:
/// Apple's public podcast directory and the podcast's own feed. No account, key or tracking.
enum PodcastClient {
    enum ClientError: LocalizedError {
        case unsupported(service: String)
        case noFeed
        case notFound
        case server(status: Int)

        var errorDescription: String? {
            switch self {
            case .unsupported(let service):
                "\(service) keeps its episodes inside its own app, so they can't be downloaded. "
                    + "Search for the podcast by name instead: most shows also publish a public feed."
            case .noFeed:
                "No podcast feed was found at that link. Try searching by the podcast's name, "
                    + "or paste its RSS feed or Apple Podcasts link."
            case .notFound:
                "That podcast isn't available as a public feed. Some shows are only in Apple Podcasts or Spotify."
            case .server(let status):
                "The podcast's server didn't answer (error \(status)). Try again later."
            }
        }
    }

    /// Sent with every request, so podcast hosts can count downloads by app as they do for others.
    static let userAgent = "Lectern/\(AppVersion.marketing) (iPhone podcast player)"

    /// Shows matching a name, from the store of the iPhone's region.
    static func search(_ term: String) async throws -> [PodcastSearchResult] {
        let url = PodcastDirectory.searchURL(term: term, country: Locale.current.region?.identifier)
        return try PodcastDirectory.results(from: try await data(from: url))
    }

    /// The feed of a show found in a search.
    static func feed(for result: PodcastSearchResult) async throws -> PodcastFeed {
        guard let feedURL = result.feedURL else { throw ClientError.notFound }
        return try await feed(at: feedURL)
    }

    /// Follows whatever was pasted to a list of episodes. Names are searched with `search` instead.
    static func resolve(_ link: PodcastLink) async throws -> PodcastFeed {
        switch link {
        case .search, .empty:
            throw ClientError.noFeed
        case .unsupported(let service):
            throw ClientError.unsupported(service: service)
        case .applePodcast(let id):
            let shows = try PodcastDirectory.results(from: try await data(from: PodcastDirectory.lookupURL(id: id)))
            guard let feedURL = shows.first?.feedURL else { throw ClientError.notFound }
            return try await feed(at: feedURL)
        case .audioFile(let url):
            return .single(audio: url)
        case .web(let url):
            return try await feedOrPage(at: url)
        }
    }

    /// A feed, or a web page that links to one, or an audio file without an extension in its link.
    private static func feedOrPage(at url: URL) async throws -> PodcastFeed {
        let (body, response) = try await fetch(url, peek: true)
        if let type = response.mimeType?.lowercased(), type.hasPrefix("audio/") || type == "video/mp4" {
            return .single(audio: url, mimeType: type)
        }
        if PodcastFeedParser.looksLikeFeed(body) {
            return try PodcastFeedParser.parse(body, feedURL: response.url ?? url)
        }
        let html = String(bytes: body, encoding: .utf8) ?? String(bytes: body, encoding: .isoLatin1) ?? ""
        for feedURL in FeedDiscovery.feedLinks(inHTML: html, pageURL: response.url ?? url).prefix(3) {
            if let found = try? await feed(at: feedURL), !found.episodes.isEmpty { return found }
        }
        throw ClientError.noFeed
    }

    static func feed(at url: URL) async throws -> PodcastFeed {
        let (body, response) = try await fetch(url)
        do {
            return try PodcastFeedParser.parse(body, feedURL: response.url ?? url)
        } catch {
            throw ClientError.noFeed
        }
    }

    static func data(from url: URL) async throws -> Data {
        try await fetch(url).data
    }

    /// GETs a link over https first, then as given when it is plain http and https fails.
    /// With `peek`, an audio link is only looked at (HEAD), so a pasted episode isn't downloaded twice.
    private static func fetch(_ url: URL, peek: Bool = false) async throws -> (data: Data, response: URLResponse) {
        do {
            return try await get(PodcastLink.secure(url), peek: peek)
        } catch let error as ClientError {
            throw error
        } catch {
            guard url.scheme?.lowercased() == "http" else { throw error }
            return try await get(url, peek: peek)
        }
    }

    private static func get(_ url: URL, peek: Bool) async throws -> (data: Data, response: URLResponse) {
        if peek, let head = try? await response(to: request(url, method: "HEAD")),
           let type = head.mimeType?.lowercased(), type.hasPrefix("audio/") {
            return (Data(), head)
        }
        let (data, response) = try await URLSession.shared.data(for: request(url, method: "GET"))
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw http.statusCode == 404 ? ClientError.noFeed : ClientError.server(status: http.statusCode)
        }
        return (data, response)
    }

    private static func response(to request: URLRequest) async throws -> URLResponse {
        let (_, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw ClientError.server(status: http.statusCode)
        }
        return response
    }

    static func request(_ url: URL, method: String = "GET") -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = method
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        return request
    }
}
