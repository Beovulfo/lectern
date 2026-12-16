import Foundation

/// What someone typed or pasted in "Add a podcast": a name to search for, or a link to follow.
public enum PodcastLink: Equatable, Sendable {
    /// Not a link: search the podcast directory for it.
    case search(String)
    /// An Apple Podcasts (or Overcast) link: the show's id in Apple's directory.
    case applePodcast(id: Int)
    /// A link straight to an audio file.
    case audioFile(URL)
    /// A service that keeps its episodes inside its own app (Spotify, YouTube, Audible).
    case unsupported(service: String)
    /// Any other link: an RSS feed or a podcast's website, found out once it is fetched.
    case web(URL)
    /// Nothing usable.
    case empty

    /// Reads a name or a link. "feed://", "itpc://" and "pcast://" links become https.
    public static func classify(_ input: String) -> PodcastLink {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return .empty }
        guard let url = url(from: text) else { return .search(text) }
        let host = (url.host ?? "").lowercased()
        if let service = unsupportedService(host: host) { return .unsupported(service: service) }
        if let id = appleID(host: host, path: url.path) { return .applePodcast(id: id) }
        if isAudioFile(url) { return .audioFile(url) }
        return .web(url)
    }

    /// Audio file extensions podcast enclosures use.
    static let audioExtensions: Set<String> = ["mp3", "m4a", "m4b", "aac", "mp4", "wav", "flac"]

    static func isAudioFile(_ url: URL) -> Bool {
        audioExtensions.contains(url.pathExtension.lowercased())
    }

    /// A URL for text that looks like a link: has a scheme, or is one word with a dot ("example.com/feed").
    static func url(from text: String) -> URL? {
        guard !text.contains(where: \.isWhitespace) else { return nil }
        var candidate = text
        for scheme in ["feed:", "itpc:", "pcast:", "podcast:"] where candidate.lowercased().hasPrefix(scheme) {
            candidate = String(candidate.dropFirst(scheme.count))
            if candidate.hasPrefix("//") { candidate = "https:" + candidate }
        }
        if !candidate.contains("://") {
            guard candidate.contains("."), !candidate.hasPrefix(".") else { return nil }
            candidate = "https://" + candidate
        }
        guard let url = URL(string: candidate), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", let host = url.host, host.contains(".")
        else { return nil }
        return url
    }

    private static func unsupportedService(host: String) -> String? {
        let services: [(suffix: String, name: String)] = [
            ("spotify.com", "Spotify"), ("spotify.link", "Spotify"),
            ("youtube.com", "YouTube"), ("youtu.be", "YouTube"),
            ("audible.com", "Audible"), ("audible.co.uk", "Audible"), ("audible.es", "Audible"),
            ("audible.de", "Audible"), ("audible.fr", "Audible"), ("music.apple.com", "Apple Music"),
            ("music.amazon.com", "Amazon Music"),
        ]
        return services.first { host == $0.suffix || host.hasSuffix("." + $0.suffix) }?.name
    }

    /// The show id in "podcasts.apple.com/…/id1234567890" or "overcast.fm/itunes1234567890".
    static func appleID(host: String, path: String) -> Int? {
        let prefix: String
        if host == "podcasts.apple.com" || host == "itunes.apple.com" {
            prefix = "id"
        } else if host == "overcast.fm" || host == "www.overcast.fm" {
            prefix = "itunes"
        } else {
            return nil
        }
        for part in path.split(separator: "/") where part.hasPrefix(prefix) {
            let digits = part.dropFirst(prefix.count)
            if !digits.isEmpty, digits.allSatisfy(\.isNumber), let id = Int(digits) { return id }
        }
        return nil
    }

    /// The same link over https: tried first, so plain-http feeds still load when their server allows it.
    public static func secure(_ url: URL) -> URL {
        guard url.scheme?.lowercased() == "http",
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url }
        components.scheme = "https"
        if components.port == 80 { components.port = nil }
        return components.url ?? url
    }
}
