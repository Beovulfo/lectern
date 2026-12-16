import Foundation

/// Finds a podcast's feed on its website, from the `<link rel="alternate">` tags in the page's head.
public enum FeedDiscovery {
    /// The page's RSS and Atom feed links, in page order, resolved against the page's address.
    public static func feedLinks(inHTML html: String, pageURL: URL) -> [URL] {
        linkTags(in: html).compactMap { attributes -> URL? in
            let rel = (attributes["rel"] ?? "").lowercased()
            let type = (attributes["type"] ?? "").lowercased()
            guard rel.split(separator: " ").contains("alternate"),
                  type.contains("rss") || type.contains("atom"),
                  let href = attributes["href"], !href.isEmpty
            else { return nil }
            let decoded = href.replacingOccurrences(of: "&amp;", with: "&")
            return URL(string: decoded, relativeTo: pageURL)?.absoluteURL
        }
    }

    /// The attributes of every `<link …>` tag, with lowercased names.
    static func linkTags(in html: String) -> [[String: String]] {
        var tags: [[String: String]] = []
        var rest = html[...]
        while let start = rest.range(of: "<link", options: .caseInsensitive) {
            guard let end = rest[start.upperBound...].firstIndex(of: ">") else { break }
            tags.append(attributes(in: String(rest[start.upperBound..<end])))
            rest = rest[rest.index(after: end)...]
        }
        return tags
    }

    /// Reads `name="value"`, `name='value'` and `name=value` pairs.
    static func attributes(in tag: String) -> [String: String] {
        var result: [String: String] = [:]
        var index = tag.startIndex
        func skipSpaces() {
            while index < tag.endIndex, tag[index].isWhitespace || tag[index] == "/" { index = tag.index(after: index) }
        }
        while index < tag.endIndex {
            skipSpaces()
            let nameStart = index
            while index < tag.endIndex, !tag[index].isWhitespace, tag[index] != "=" { index = tag.index(after: index) }
            let name = tag[nameStart..<index].lowercased()
            guard index < tag.endIndex, tag[index] == "=" else { continue }
            index = tag.index(after: index)
            var value = ""
            if index < tag.endIndex, tag[index] == "\"" || tag[index] == "'" {
                let quote = tag[index]
                index = tag.index(after: index)
                let valueStart = index
                while index < tag.endIndex, tag[index] != quote { index = tag.index(after: index) }
                value = String(tag[valueStart..<index])
                if index < tag.endIndex { index = tag.index(after: index) }
            } else {
                let valueStart = index
                while index < tag.endIndex, !tag[index].isWhitespace { index = tag.index(after: index) }
                value = String(tag[valueStart..<index])
            }
            if !name.isEmpty { result[name] = value }
        }
        return result
    }
}
