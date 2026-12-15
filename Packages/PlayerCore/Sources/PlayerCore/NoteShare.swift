import Foundation

/// The text that goes with a voice note shared to another app, usually an AI chat: where in the
/// episode it was recorded, what was being said, and the note itself, so the AI has the context.
public enum NoteShare {
    public static func message(note: String?, episodeTitle: String, playlistName: String,
                               position: TimeInterval, passage: String?) -> String {
        var parts = ["I'm studying “\(episodeTitle)” from “\(playlistName)”. "
            + "At \(NotesDocument.clock(position)) I paused to record this note."]
        if let passage = passage?.trimmingCharacters(in: .whitespacesAndNewlines), !passage.isEmpty {
            parts.append("What was said just before:\n“\(passage)”")
        }
        if let note = note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            parts.append("My note:\n\(note)")
        } else {
            parts.append("My note is in the attached recording.")
        }
        parts.append("Please answer my question or explain this part.")
        parts.append(ShareCredit.line)
        return parts.joined(separator: "\n\n")
    }
}
