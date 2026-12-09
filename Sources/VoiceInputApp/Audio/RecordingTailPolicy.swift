import Foundation

/// How long the recorder keeps capturing after the Fn key is released.
///
/// People release the key while the last syllable is still sounding, and the
/// input tap delivers audio in blocks that are dropped when the engine stops.
/// Without a tail the final word reaches the model cut in half, and the model
/// guesses a different word from the fragment.
enum RecordingTailPolicy {
    static let defaultsKey = "recordingTailMilliseconds"
    static let defaultMilliseconds = 400
    static let maximumMilliseconds = 1_000

    /// `defaults write <bundle id> recordingTailMilliseconds -int 0` turns the tail off.
    static func tail(defaults: UserDefaults = .standard) -> TimeInterval {
        let stored = defaults.object(forKey: defaultsKey) as? Int
        return seconds(storedMilliseconds: stored)
    }

    static func seconds(storedMilliseconds: Int?) -> TimeInterval {
        let milliseconds = min(max(storedMilliseconds ?? defaultMilliseconds, 0), maximumMilliseconds)
        return TimeInterval(milliseconds) / 1_000
    }
}
