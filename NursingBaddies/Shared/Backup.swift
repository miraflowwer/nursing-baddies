import Foundation

// One readable file: her items, semesters and days in advance. The saved work and the converted sheet are this file; a backup is a zip of it and her attached files.
struct Backup: Codable {
    static let current = 4
    var format: Int = Backup.current
    var saved: Date?
    var items: [Work]
    var terms: [Term]?
    var lead: [String: Int]?
    // New deadlines she has not looked over yet
    var waiting: [Work]?
    // Those of them that are to be deleted, and what she has corrected
    var erasing: [UUID]?
    var lessons: [Vocabulary.Lesson]?
    // Only in files from an earlier version: work she had started early
    var pulled: [UUID]?
    // Where it was read from, with her files beside it
    var folder: URL?
    enum CodingKeys: String, CodingKey { case format, saved, items, terms, lead, waiting, erasing, lessons, pulled }
    static let name = "Work.json"
    // Those of deadlines that still wait as well
    private var attached: [Attachment] { (items + (waiting ?? [])).flatMap(\.files) }
    var missing: Int { folder.map { f in attached.filter { $0.link == nil && $0.file(in: f.appending(path: "Files")) == nil }.count } ?? 0 }
    var fullTerms: [Term] { Term.complete(terms ?? Term.standard, for: items) }
    // What was started early then is in progress now
    var fullItems: [Work] { let early = Set(pulled ?? []); return items.map { w in var w = w; if early.contains(w.id), w.status == "Not Started" { w.status = "In Progress" }; return w } }
    private var sound: Bool {
        let t = terms ?? []
        return Set(items.map(\.id)).count == items.count && items.allSatisfy { Term.valid($0.term) } && (terms == nil || !t.isEmpty) && t.allSatisfy { x in Term.valid(x.id) && Set(x.subjects.map(\.name)).count == x.subjects.count && !x.subjects.contains { $0.name.isEmpty } } && Set(t.map(\.id)).count == t.count
    }
    // Drafts waiting on the front sheet are repaired rather than refusing the whole planner file
    private mutating func repairWaiting() {
        guard let raw = waiting else { return }
        let newest = fullTerms.last?.id ?? 12
        var seen: [UUID: Work] = [:], out: [Work] = []
        for var w in raw {
            if !Term.valid(w.term) { w.term = newest }
            if let prior = seen[w.id] {
                if prior == w { continue }
                w.id = UUID()
            }
            seen[w.id] = w; out.append(w)
        }
        waiting = out
    }
    var fullLead: [String: Int] { Store.standardLead.merging((lead ?? [:]).filter { Store.standardLead[$0.key] != nil && Store.leadRange.contains($0.value) }) { $1 } }

    enum Trouble: LocalizedError {
        case newer, other
        var errorDescription: String? { self == .newer ? "It was made by a newer version of the app. Update the app, then try again." : "It is not a Nursing Baddies backup, or it is damaged. Nothing was changed." }
    }
    static func read(_ url: URL) throws -> Backup {
        struct Head: Decodable { let format: Int }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        if data.starts(with: [0x50, 0x4B]) { return try unpack(url) }
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
        guard let head = try? d.decode(Head.self, from: data) else { throw Trouble.other }
        if head.format > current { throw Trouble.newer }
        guard var b = try? d.decode(Backup.self, from: data), b.sound else { throw Trouble.other }
        b.repairWaiting(); b.folder = url.deletingLastPathComponent(); return b
    }
    // The saved work is the plain file, a backup is a zip of it. A zip made again by hand holds everything one folder down.
    private static func unpack(_ zip: URL) throws -> Backup {
        let fm = FileManager.default, dir = scratch()
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true); try ditto(["-x", "-k", zip.path, dir.path])
            let inside = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            guard let file = ([dir] + inside).map({ $0.appending(path: name) }).first(where: { fm.fileExists(atPath: $0.path) }), !(try Data(contentsOf: file)).starts(with: [0x50, 0x4B]) else { throw Trouble.other }
            return try read(file)
        } catch { try? fm.removeItem(at: dir); throw error is Trouble ? error : Trouble.other }
    }
    // Everything in one zip, built aside and then moved, so a failure never leaves half a backup
    func pack(to url: URL, files: URL?) throws {
        let fm = FileManager.default, dir = Backup.scratch(), out = Backup.scratch().appendingPathExtension("zip"); defer { try? fm.removeItem(at: dir); try? fm.removeItem(at: out) }
        try write(to: dir.appending(path: Backup.name))
        if let files { for a in attached { if let from = a.file(in: files), let to = a.place(in: dir.appending(path: "Files")) { if fm.fileExists(atPath: to.path) { continue }; try fm.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true); try fm.copyItem(at: from, to: to) } } }
        try Backup.ditto(["-c", "-k", "--norsrc", dir.path, out.path])
        if fm.fileExists(atPath: url.path) { _ = try fm.replaceItemAt(url, withItemAt: out) } else { try fm.moveItem(at: out, to: url) }
    }
    // Removes what a zip was unpacked into
    func discard() { if let folder, folder.path.contains(Backup.mark) { let c = folder.pathComponents, n = c.firstIndex { $0.hasPrefix(Backup.mark) }!; try? FileManager.default.removeItem(atPath: NSString.path(withComponents: Array(c[...n]))) } }
    private static let mark = "nursing-baddies-backup-"
    private static func scratch() -> URL { URL.temporaryDirectory.appending(path: mark + UUID().uuidString) }
    // The system's own archiver, because Foundation has none
    static func ditto(_ arguments: [String]) throws {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto"); p.arguments = arguments; p.standardError = FileHandle.nullDevice
        try p.run(); p.waitUntilExit(); if p.terminationStatus != 0 { throw CocoaError(.fileWriteUnknown) }
    }
    func write(to url: URL) throws {
        let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]; e.dateEncodingStrategy = .iso8601
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try e.encode(self).write(to: url, options: .atomic)
    }
    // Drawing the screens uses a file of its own, so it never touches real work
    // A test copy has its own bundle name, so it never opens her saved work, however it is started
    static let testing = ProcessInfo.processInfo.environment["SHOOT"] != nil || Bundle.main.bundleIdentifier?.hasPrefix("local.nursingbaddies.try") == true
    static let home: URL = !testing
        ? URL.applicationSupportDirectory.appending(path: "Nursing Baddies").appending(path: name)
        : URL.temporaryDirectory.appending(path: "nursing-baddies-\(UUID().uuidString)/Work.json")
}
