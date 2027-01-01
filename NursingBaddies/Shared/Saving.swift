import Foundation

// Writes stand in one line off the main thread, so an older one never lands on a newer one
enum Saving {
    static let pause = 0.3
    fileprivate static let line = DispatchQueue(label: "saving", qos: .utility)
    // Files with changes that are not on their way yet, and how many writes there were. Both on the main thread.
    fileprivate static var waiting: Set<URL> = []
    fileprivate(set) static var writes = 0
    // Files whose last write failed. Only touched on the line.
    fileprivate static var failed: Set<URL> = []
    fileprivate static let trouble = "Your last change could not be saved. "
}

extension Store {
    func save() {
        guard saving, let file else { return }
        guard gathers else { return write(to: file, at: true) }
        if Saving.waiting.insert(file).inserted { DispatchQueue.main.asyncAfter(deadline: .now() + Saving.pause) { if Saving.waiting.contains(file) { self.write(to: file, at: false) } } }
    }
    // Collected changes are written here, for example before the app closes. It returns once everything is on the disk.
    func flush() {
        guard let file else { return }; let failed = Saving.line.sync { Saving.failed.contains(file) }
        if failed || Saving.waiting.contains(file) { write(to: file, at: true) }
    }
    private func write(to file: URL, at once: Bool) {
        // An id stays in `erased` after its deadline left the list, for undo. The file needs only those that wait.
        var b = backup; let ids = Set(batch.map(\.id)), gone = erased.intersection(ids); b.erasing = gone.isEmpty ? nil : Array(gone)
        Saving.waiting.remove(file); Saving.writes += 1
        func attempt() -> String? { do { try b.write(to: file); Saving.failed.remove(file); return nil } catch { Saving.failed.insert(file); return Saving.trouble + error.localizedDescription } }
        func tell(_ why: String?) { if let why { problem = why } else if problem?.hasPrefix(Saving.trouble) == true { problem = nil } }
        if once { tell(Saving.line.sync(execute: attempt)) } else { Saving.line.async { let why = attempt(); DispatchQueue.main.async { tell(why) } } }
    }
}
