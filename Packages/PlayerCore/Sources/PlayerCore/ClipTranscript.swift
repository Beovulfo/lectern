import Foundation

/// The words spoken in a clip, and the message shared with it.
public enum ClipTranscript {
    /// Sidecar transcript names for an episode, in order of preference: "ep.vtt", then "ep.srt".
    public static func sidecarURLs(forEpisodeAt url: URL) -> [URL] {
        let base = url.deletingPathExtension()
        return ["vtt", "srt"].map { base.appendingPathExtension($0) }
    }

    /// Text of every cue that overlaps the clip, in order, as one paragraph.
    public static func text(of cues: [TranscriptCue], in range: ClipRange) -> String {
        cues.filter { $0.end > range.start && $0.start < range.end }
            .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// The message that goes with the audio: the note, the quoted transcript, where it comes from, and the credit.
    public static func message(note: String, transcript: String?, episodeTitle: String, range: ClipRange) -> String {
        var parts: [String] = []
        let note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { parts.append(note) }
        if let transcript = transcript?.trimmingCharacters(in: .whitespacesAndNewlines), !transcript.isEmpty {
            parts.append("“\(transcript)”")
        }
        parts.append("— \(episodeTitle), \(ClipRange.stamp(range.start).replacingOccurrences(of: ".", with: ":"))")
        parts.append(ShareCredit.line)
        return parts.joined(separator: "\n\n")
    }
}
