import Foundation

/// How far to step back when playback resumes after a pause, so the last sentence isn't lost:
/// nothing after a short pause, 5 s after a minute or more, 15 s after an hour or more.
public enum ResumeRewind {
    public static func seconds(afterPause pause: TimeInterval) -> TimeInterval {
        switch pause {
        case ..<60: 0
        case ..<3600: 5
        default: 15
        }
    }
}
