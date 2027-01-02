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

// A build made by hand has number 1. It stays as it is, or the published app would replace the one being worked on.
enum Release { static func updates(_ build: String?) -> Bool { build.flatMap { Int($0) }.map { $0 > 1 } ?? false } }

extension Store {
    var canRestart: Bool {
        draft.isEmpty && talk == nil && naming == nil && !jotting && dating == nil &&
        open == nil && blank == nil && viewing == nil && carrying == nil && problem == nil && saving
    }
}
