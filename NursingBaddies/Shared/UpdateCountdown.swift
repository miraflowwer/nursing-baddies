import Foundation

struct UpdateCountdown {
    static let duration = 8
    private var started: TimeInterval?
    private(set) var remaining: Int?

    mutating func advance(at now: TimeInterval, automatic: Bool, safe: Bool) -> Bool {
        guard automatic, safe else { self = Self(); return false }
        let start = started ?? now
        started = start
        let seconds = max(0, Self.duration - Int(now - start))
        remaining = seconds
        return seconds == 0
    }
}

extension Store {
    var canRestart: Bool {
        draft.isEmpty && talk == nil && naming == nil && !jotting && dating == nil &&
        open == nil && viewing == nil && carrying == nil && problem == nil && saving
    }
}
