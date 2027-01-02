import SwiftUI
import Observation
import os

let cal = Calendar(identifier: .gregorian)
func day(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d))! }
// "2027-01-04" as a day, or nothing when there is no such day
func day(_ stamp: String) -> Date? {
    let b = Array(stamp.utf8)
    if b.count == 10, b[4] == 45, b[7] == 45,
       b[0] >= 48, b[0] <= 57, b[1] >= 48, b[1] <= 57, b[2] >= 48, b[2] <= 57, b[3] >= 48, b[3] <= 57,
       b[5] >= 48, b[5] <= 57, b[6] >= 48, b[6] <= 57, b[8] >= 48, b[8] <= 57, b[9] >= 48, b[9] <= 57 {
        let y = Int(b[0] - 48) * 1000 + Int(b[1] - 48) * 100 + Int(b[2] - 48) * 10 + Int(b[3] - 48)
        let m = Int(b[5] - 48) * 10 + Int(b[6] - 48)
        let d = Int(b[8] - 48) * 10 + Int(b[9] - 48)
        guard (1...12).contains(m), (1...31).contains(d) else { return nil }
        let date = day(y, m, d)
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return c.year == y && c.month == m && c.day == d ? date : nil
    }
    let p = stamp.split(separator: "-").compactMap { Int($0) }
    return p.count == 3 ? { $0.says(Work.stamp) == stamp ? $0 : nil }(day(p[0], p[1], p[2])) : nil
}
extension Date {
    func adding(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: self)! }
    // Making a formatter is slow and the page asks for many dates, so each format is made once
    private static let formats = NSCache<NSString, DateFormatter>()
    func says(_ f: String) -> String {
        if f == Work.stamp {
            let c = cal.dateComponents([.year, .month, .day], from: self)
            if let y = c.year, let m = c.month, let d = c.day, (0...9999).contains(y), (1...12).contains(m), (1...31).contains(d) {
                return stampASCII(y, m, d)
            }
        }
        if let x = Date.formats.object(forKey: f as NSString) { return x.string(from: self) }
        let x = DateFormatter(); x.locale = Locale(identifier: "en_US"); x.dateFormat = f; Date.formats.setObject(x, forKey: f as NSString); return x.string(from: self)
    }
}
@inline(__always) func stampASCII(_ y: Int, _ m: Int, _ d: Int) -> String {
    let bytes: [UInt8] = [
        48 + UInt8((y / 1000) % 10), 48 + UInt8((y / 100) % 10), 48 + UInt8((y / 10) % 10), 48 + UInt8(y % 10), 45,
        48 + UInt8((m / 10) % 10), 48 + UInt8(m % 10), 45,
        48 + UInt8((d / 10) % 10), 48 + UInt8(d % 10),
    ]
    return String(bytes: bytes, encoding: .ascii)!
}

func monthStart(_ d: Date) -> Date { cal.date(from: cal.dateComponents([.year, .month], from: d))! }
// Always six weeks from a Sunday, so the calendar keeps its height and the end of a month shows the week after it
func monthDays(_ month: Date) -> [Date] { let first = monthStart(month), lead = cal.component(.weekday, from: first) - 1; return (0..<42).map { first.adding($0 - lead) } }

let types = ["Project", "Exam", "Assignment", "Test", "Reporting", "Activity", "RDR", "Retdem", "Lab"]
let statuses = ["Not Started", "In Progress", "On Hold", "Passed", "Reviewed", "Finished"]
let priorities = ["Very High", "High", "Medium", "Low", "Very Low"]
let complete: Set<String> = ["Passed", "Reviewed", "Finished"]

struct Work: Identifiable, Codable, Equatable {
    var id = UUID(), title: String, subject: String, part = "", type = "", priority = "Medium", status = "Not Started"
    var due: Date?, loose = "", time = "", note = "", term = 12, doneOn: Date?, files: [Attachment] = []
    // Days in advance for this item alone. Without it the number of its type counts.
    var lead: Int?
    // What its status was before it was done, so putting it back does not lose that it was started, also after a restart
    var before: String?
    var done: Bool { complete.contains(status) }
    // Her wording stays as she typed it; only the first letter is raised, and only on screen
    var heading: String { title.prefix(1).uppercased() + title.dropFirst() }
    var course: String { [subject, part].filter { !$0.isEmpty }.joined(separator: " ") }
    // The calendar day an item belongs to. Undated work appears on the day it was finished.
    var date: Date? { due ?? doneOn }
    var dueSort: Date { due ?? .distantFuture }
    var rank: Int {
        switch priority {
        case "Very High": 0
        case "High": 1
        case "Medium": 2
        case "Low": 3
        case "Very Low": 4
        default: 2
        }
    }
    // Minutes from midnight, for the order within a day. Without a readable time it comes after the others.
    var clock: Int {
        if time.isEmpty { return 24 * 60 }
        let u = time.utf8
        guard u.allSatisfy({ $0 < 128 }) else { return Work.clockFallback(time) }
        var i = u.startIndex
        let end = u.endIndex
        while i < end {
            let b0 = u[i]
            if b0 >= 48 && b0 <= 57 {
                var h = Int(b0 - 48)
                var j = u.index(after: i)
                if j < end {
                    let b1 = u[j]
                    if b1 >= 48 && b1 <= 57 {
                        h = h * 10 + Int(b1 - 48)
                        j = u.index(after: j)
                    }
                }
                var mins = 0
                if j < end, u[j] == 58 { // ':'
                    let m0i = u.index(after: j)
                    if m0i < end, u[m0i] >= 48, u[m0i] <= 57 {
                        let m1i = u.index(after: m0i)
                        if m1i < end, u[m1i] >= 48, u[m1i] <= 57 {
                            mins = Int(u[m0i] - 48) * 10 + Int(u[m1i] - 48)
                            j = u.index(after: m1i)
                        }
                    }
                }
                while j < end {
                    let ws = u[j]
                    if ws == 32 || (ws >= 9 && ws <= 13) { j = u.index(after: j) } else { break }
                }
                if j < end {
                    let ap = u[j]
                    if ap == 65 || ap == 97 { return (h % 12) * 60 + mins }
                    if ap == 80 || ap == 112 { return (h % 12 + 12) * 60 + mins }
                }
                return h * 60 + mins
            }
            i = u.index(after: i)
        }
        return 24 * 60
    }
    static func clockFallback(_ time: String) -> Int {
        guard let m = time.firstMatch(of: #/(\d{1,2})(?::(\d{2}))?\s*([AaPp])?/#), let h = Int(m.1) else { return 24 * 60 }
        return (m.3.map { h % 12 + ($0.lowercased() == "p" ? 12 : 0) } ?? h) * 60 + (m.2.flatMap { Int($0) } ?? 0)
    }
    init(title: String, subject: String) { self.title = title; self.subject = subject }
    mutating func turn(to s: String, on day: Date) {
        let now = complete.contains(s); if now, !done { before = status == "Not Started" ? nil : status } else if !now { before = nil }
        status = s; doneOn = now ? day : nil
    }
    // Takes over the facts in which another deadline has changed, and keeps its own in all others
    mutating func follow(_ new: Work, since old: Work) {
        func take<T: Equatable>(_ k: WritableKeyPath<Work, T>) { if new[keyPath: k] != old[keyPath: k] { self[keyPath: k] = new[keyPath: k] } }
        take(\.title); take(\.part); take(\.type); take(\.priority); take(\.time); take(\.note); take(\.files); take(\.lead)
        // These say one thing together
        if (new.subject, new.term) != (old.subject, old.term) { subject = new.subject; term = new.term }
        if (new.due, new.loose) != (old.due, old.loose) { due = new.due; loose = new.loose }
        if (new.status, new.doneOn) != (old.status, old.doneOn) { status = new.status; doneOn = new.doneOn; before = new.before }
    }
    enum CodingKeys: String, CodingKey { case id, title, subject, part, type, priority, status, due, loose, time, note, term, doneOn, files, lead, before }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func s(_ k: CodingKeys) throws -> String { try c.decodeIfPresent(String.self, forKey: k) ?? "" }
        // A date that cannot be read stops the whole file, so a deadline never goes missing quietly
        func date(_ k: CodingKeys) throws -> Date? {
            let t = try s(k); if t.isEmpty { return nil }
            guard let d = day(t) else { throw DecodingError.dataCorruptedError(forKey: k, in: c, debugDescription: "Unreadable date \(t)") }
            return d
        }
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decode(String.self, forKey: .title); subject = try s(.subject); part = try s(.part); type = try s(.type); loose = try s(.loose); time = try s(.time); note = try s(.note)
        priority = try c.decodeIfPresent(String.self, forKey: .priority) ?? "Medium"; status = try c.decodeIfPresent(String.self, forKey: .status) ?? "Not Started"
        term = try c.decode(Int.self, forKey: .term); due = try date(.due); doneOn = try date(.doneOn); files = try c.decodeIfPresent([Attachment].self, forKey: .files) ?? []; lead = try c.decodeIfPresent(Int.self, forKey: .lead).flatMap { Store.leadRange.contains($0) ? $0 : nil }
        before = try c.decodeIfPresent(String.self, forKey: .before).flatMap { statuses.contains($0) && !complete.contains($0) ? $0 : nil }
    }
    static let stamp = "yyyy-MM-dd"
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(term, forKey: .term)
        for (k, v) in [(CodingKeys.title, title), (.subject, subject), (.part, part), (.type, type), (.priority, priority), (.status, status), (.loose, loose), (.time, time), (.note, note)] { try c.encode(v, forKey: k) }
        try c.encodeIfPresent(due?.says(Work.stamp), forKey: .due); try c.encodeIfPresent(doneOn?.says(Work.stamp), forKey: .doneOn)
        if !files.isEmpty { try c.encode(files, forKey: .files) }; try c.encodeIfPresent(lead, forKey: .lead); try c.encodeIfPresent(before, forKey: .before)
    }
}

extension Color {
    // In light and in dark, and stronger in both for anyone who has asked the Mac for more contrast
    static func hex(_ light: Int, _ dark: Int, strong: (Int, Int)? = nil) -> Color {
        Color(nsColor: NSColor(name: nil) { a in
            let pair = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? strong ?? (light, dark) : (light, dark)
            let h = a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? pair.1 : pair.0
            return NSColor(srgbRed: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255, alpha: 1)
        })
    }
    // The planner while something new lies in front of it
    static let back = hex(0xF0F0F2, 0x101011)
    static let page = hex(0xFDFDFD, 0x19191B), ink = hex(0x19191B, 0xF0F0F2, strong: (0x000000, 0xFFFFFF)), soft = hex(0x68686E, 0x9D9DA4, strong: (0x3C3C41, 0xD2D2D8))
    // Between two lines of the sheet, and under words that can be changed
    static let hair = hex(0xE4E4E9, 0x303036, strong: (0x8E8E95, 0x77777F)), line = hex(0xB3B3BA, 0x4C4C53, strong: (0x5A5A60, 0xA8A8B0))
    // The pink of the bow says where things happen: today, the caret, and the line that is about to take a deadline
    static let caret = hex(0xD9468F, 0xFF8DC3, strong: (0xB02A6E, 0xFFA9D2))
}

// One pace for everything that moves. With Reduce Motion on, things change in place.
enum Motion {
    static var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    // Lines that fold, open and change their order, then one deadline that changes
    static var step: Animation? { still ? nil : .smooth(duration: 0.62) }
    static var flow: Animation? { still ? nil : .smooth(duration: 0.48) }
    static var tick: Animation? { still ? nil : .easeInOut(duration: 0.34) }
    // Her words moving along the line while she speaks
    static var slide: Animation? { still ? nil : .smooth(duration: 0.4) }
    static let fade = Animation.easeOut(duration: 0.24), leave = Animation.easeOut(duration: 0.2), arrive = Animation.easeInOut(duration: 0.34).delay(0.24)
}

enum Look: String, CaseIterable { case automatic = "Automatic", light = "Light", dark = "Dark" }
enum Page: String, CaseIterable { case home = "Home", days = "Days", week = "Week", month = "Month"; var key: Int { Page.allCases.firstIndex(of: self)! + 1 } }
struct Toast: Equatable { let id = UUID(); let text: String; var undo = true }

@Observable final class Store {
    var items: [Work] { didSet { itemsVersion &+= 1; save() } }
    var today: Date { didSet { todayVersion &+= 1 } }
    // Her semesters, oldest first. New work goes into the last one unless its subject belongs to an earlier one.
    var terms = Term.standard { didSet { termsVersion &+= 1; save() } }
    @ObservationIgnored var itemsVersion: UInt64 = 0
    @ObservationIgnored var batchVersion: UInt64 = 0
    @ObservationIgnored var termsVersion: UInt64 = 0
    @ObservationIgnored var todayVersion: UInt64 = 0
    @ObservationIgnored var leadVersion: UInt64 = 0
    @ObservationIgnored private let cacheLock = OSAllocatedUnfairLock<CacheBox>(initialState: CacheBox())
    @ObservationIgnored let shelvesCache = OSAllocatedUnfairLock<(key: (UInt64, UInt64, UInt64), value: [Term])?>(initialState: nil)
    private struct CacheBox {
        var openedVersion: UInt64 = .max
        var opened: [Work] = []
        var workKey: (UInt64, UInt64) = (.max, .max)
        var workByID: [UUID: Work] = [:]
    }
    // The planner lists the work by subject, as her sheet did, or by day, week and month
    var page = Page.home
    // The count she has chosen in the totals, and the band a new row is being written on
    var sieve: Sieve?
    var blank: Place?
    // The new deadline her words are about, what was understood last, what has to be asked, and what of the planner is to be deleted
    var spoken: UUID?
    var understoodLast = "" { didSet { if talk != nil, understoodLast != oldValue, !understoodLast.isEmpty, !undoing { said.append(history.count) } } }
    // How many steps there were when each order was carried out. Later steps are undone before it.
    @ObservationIgnored var said: [Int] = []
    @ObservationIgnored var undoing = false
    var question = ""
    var erased: Set<UUID> = [] { didSet { if erased != oldValue { save() } } }
    // What was added since the app opened, until she looks at it
    var justAdded: Set<UUID> = []
    // A day of the week or month on show, and the year on show. Without them, today's and the newest.
    var shownDay: Date?
    var year: Int?
    // Subjects renamed since she began to speak. Her words are read again and still hold the old name.
    struct Renamed: Equatable { let from: String, to: String, term: Int }
    var renamed: [Renamed] = []
    // Whatever unfolds under a year keeps that year on show
    var unfolded: Place? { didSet { if let y = unfoldedYear { year = y } } }
    // The open deadline, where the keyboard stands, where the pointer is, and the file open over the sheet
    var open: UUID? { didSet { if open != oldValue { endNote(); naming = nil; if let open { justAdded.remove(open) } } } }
    var cursor: Stop?
    var hover: Stop?
    var viewing: UUID?
    // The deadline whose date is being picked, and the one whose title is being written
    var dating: UUID?
    var naming: UUID?
    // Deadlines as they were before they were ticked. They keep their places until she pauses, so nothing moves under the pointer.
    var settling: [UUID: Work] = [:]
    private var beat = 0
    var toast: Toast?
    // The line being typed, and what the sheet has heard of it after a short pause
    var draft = "" { didSet { if draft != oldValue { if oldValue.isEmpty { withAnimation(Motion.flow) { cursor = nil } }; listen() } } }
    var heard = ""
    var picked: Int?
    // New deadlines from several lines or from her rambling. They wait here until she has looked them over, also through a restart.
    var batch: [Work] = [] { didSet { batchVersion &+= 1; if batch != oldValue { save() } } }
    var ghost = UUID()
    // What she is saying while the microphone is open, what of it gave nothing new, and why nothing can be heard
    var talk: Talk? { didSet { if (talk == nil) != (oldValue == nil) { stayAwake(talk != nil); if talk != nil { said = [] } } } }
    var aside = Aside()
    var deaf: Deaf?
    @ObservationIgnored var ears: Ears?
    @ObservationIgnored var busy: NSObjectProtocol?
    @ObservationIgnored var tally = Tally()
    // Her words, and what she has put right in what was heard
    @ObservationIgnored var vocabulary = Vocabulary([])
    var lessons: [Vocabulary.Lesson] = []
    // Typed lines with several deadlines, sorted already
    @ObservationIgnored var sorted: (day: Date, terms: [Term], lines: [String: [Work]]) = (.distantPast, [], [:])
    // A deadline being carried, the line under it, how high the pointer was on the sheet, and how far the sheet has moved under it since
    var carrying: UUID?
    var landing: Place?
    var reach: CGPoint?
    var drift: CGFloat = 0
    // Why a file was not added, and what is wrong with the saved work
    var notAdded: String?
    var problem: String?
    static let leadRange = 0...30
    static let standardLead = ["Project": 10, "Exam": 7, "Retdem": 5, "Reporting": 5, "Test": 3, "RDR": 3, "Assignment": 2, "Activity": 2, "Lab": 2]
    var lead = Store.standardLead { didSet { leadVersion &+= 1; save() } }
    // Follows the Mac. Only screen runs choose.
    var look = Look.automatic { didSet { NSApp?.appearance = look == .automatic ? nil : NSAppearance(named: look == .dark ? .darkAqua : .aqua) } }
    // Days in advance are kept only for steps that replaced them, so undoing an edit never turns them back
    private struct Step { let items: [Work]; var terms: [Term]?, lead: [String: Int]?, batch: [Work]?, aside: Aside?, erased: Set<UUID>?, lessons: [Vocabulary.Lesson]?
        // Waiting deadlines as they were and as the step left them, and whether the whole list was replaced
        var copies: [(was: Work, now: Work)] = [], whole = false
        // What was said when it was done, and the subject it renamed
        var says: String?, renamed: Renamed?, spokenOrder = false, deltas: [WorkDelta] = []
    }
    struct WorkDelta { let id: UUID; let before: Work?; let after: Work?; let wasErased: Bool; let nowErased: Bool }
    private var history: [Step] = []
    var file: URL?
    // Copies of attached files, next to the saved work
    var files: URL? { file?.deletingLastPathComponent().appending(path: "Files") }
    var saving = false
    // The app itself collects its writes. Checks write at once.
    @ObservationIgnored var gathers = false
    // Without a file nothing is written, which is what the tests use
    init(file: URL? = nil, today: Date = cal.startOfDay(for: .now)) {
        self.today = today
        let saved = file.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        if let file, saved {
            items = []
            open(file)
            if problem != nil { items = Store.imported }
        } else {
            items = Store.imported
        }
        self.file = problem == nil || !FileManager.default.fileExists(atPath: file?.path ?? "") ? file : nil
        saving = true
        if saved, problem == nil { tidyFiles() }
    }

    // The system reports a new day at midnight, or on waking if the Mac slept through it
    func followDays() {
        for name in [Notification.Name.NSCalendarDayChanged, NSApplication.didBecomeActiveNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.turnDay(to: cal.startOfDay(for: .now)) }
        }
    }
    func turnDay(to d: Date) { guard d != today else { return }; settling = [:]; withAnimation(Motion.still ? nil : .smooth(duration: 0.9)) { today = d; justAdded = []; tidy() } }

    func days(_ d: Date) -> Int { cal.dateComponents([.day], from: today, to: d).day! }
    func leadDays(_ w: Work) -> Int { w.lead ?? lead[w.type] ?? 2 }
    // Open work counts in every semester, so an unfinished requirement never hides behind a new one
    var opened: [Work] {
        let curItems = items
        let v = itemsVersion
        if let hit = cacheLock.withLock({ $0.openedVersion == v ? $0.opened : nil }) { return hit }
        let sorted = Store.sortOpened(curItems)
        cacheLock.withLock {
            if itemsVersion == v {
                $0.openedVersion = v
                $0.opened = sorted
            }
        }
        return sorted
    }
    static func sortOpened(_ items: [Work]) -> [Work] {
        var open: [Work] = []
        open.reserveCapacity(items.count)
        for w in items where !w.done { open.append(w) }
        if open.count <= 1 { return open }
        struct Key { let due: Date; let hasLoose: Int; let clock: Int; let rank: Int; let idx: Int }
        var keys: [Key] = []
        keys.reserveCapacity(open.count)
        for i in 0..<open.count {
            let w = open[i]
            keys.append(Key(due: w.dueSort, hasLoose: w.loose.isEmpty ? 1 : 0, clock: w.clock, rank: w.rank, idx: i))
        }
        keys.sort { a, b in
            if a.due != b.due { return a.due < b.due }
            if a.hasLoose != b.hasLoose { return a.hasLoose < b.hasLoose }
            if a.clock != b.clock { return a.clock < b.clock }
            if a.rank != b.rank { return a.rank < b.rank }
            return a.idx < b.idx
        }
        var out: [Work] = []
        out.reserveCapacity(open.count)
        for k in keys { out.append(open[k.idx]) }
        return out
    }
    // By date, then by time, then by weight. Without a date, a rough one like "around January" comes first.
    static func sooner(_ a: Work, _ b: Work) -> Bool { (a.dueSort, a.loose.isEmpty ? 1 : 0, a.clock, a.rank) < (b.dueSort, b.loose.isEmpty ? 1 : 0, b.clock, b.rank) }
    // For now: what she has started, what is close enough to start, and anything due or past its date. Work on hold waits for its day.
    func isNow(_ w: Work) -> Bool { !w.done && (w.status == "In Progress" || isBound(w) || w.status != "On Hold" && isClose(w)) }
    func isClose(_ w: Work) -> Bool { w.due.map { days($0) <= leadDays(w) } ?? false }
    var now: [Work] { opened.filter(isNow) }
    // It can be started, but it is not due yet
    func isEarly(_ w: Work) -> Bool { isNow(w) && !isBound(w) }
    var late: [Work] { opened.filter { $0.due.map { days($0) < 0 } ?? false } }
    func work(_ id: UUID?) -> Work? {
        let curItems = items
        let curBatch = batch
        guard let i = id else { return nil }
        let key = (itemsVersion, batchVersion)
        if let found = cacheLock.withLock({ $0.workKey == key ? ($0.workByID[i] as Work??) : nil }) { return found }
        var map: [UUID: Work] = [:]
        map.reserveCapacity(curItems.count + curBatch.count)
        for w in curItems where map[w.id] == nil { map[w.id] = w }
        if !curBatch.isEmpty {
            var seenBatch = Set<UUID>()
            for w in curBatch where seenBatch.insert(w.id).inserted { map[w.id] = w }
        }
        let frozenMap = map
        cacheLock.withLock {
            if itemsVersion == key.0 && batchVersion == key.1 {
                $0.workKey = key
                $0.workByID = frozenMap
            }
        }
        return frozenMap[i]
    }

    // The line a deadline stands on: its own day, and Today once that has come. Starting it early does not move it.
    func home(_ w: Work) -> Place { w.done ? .done : isBound(w) ? .today : w.due.map { .day($0) } ?? .undated }
    func place(_ w: Work) -> Place { page == .home ? .subject(w.subject, w.term) : page == .days ? home(w) : w.due.map { .day($0) } ?? .undated }
    // Whether a deadline has a row on this page. Open work of a table always has one, finished work once its band is unfolded.
    private func stands(_ w: Work) -> Bool {
        switch page { case .home: w.term == semester && (!w.done || unfolded == place(w)); case .days: !w.done || w.doneOn == today && unfolded == .done; case .week, .month: unfolded == place(w) }
    }

    func show(_ p: Page) { settling = [:]; withAnimation(Motion.step) { page = p; unfolded = nil; open = nil; cursor = nil; blank = nil } }
    // Opens a line where it stands, or the finished work of a band. The second time folds it again.
    func unfold(_ p: Place) { settling = [:]; withAnimation(Motion.step) { unfolded = p == unfolded ? above(p) : usual(p); open = nil; cursor = nil; blank = nil } }
    private func usual(_ p: Place) -> Place? { latest(in: shownYear).map { p == .semester($0) } == true ? nil : p }
    // What stays open once this line is folded
    private func above(_ p: Place) -> Place? { switch p { case .subject(_, let t), .adding(let t): usual(.semester(t)); default: nil } }
    // Goes to where a deadline stands and opens it there. Work finished on other days stands under its subject.
    func approach(_ id: UUID) {
        guard let w = work(id) else { return }; settling = [:]; blank = nil; if let s = sifting, !s.takes(w) || w.done { sieve = nil }; if isNew(id) { return withAnimation(Motion.step) { open = id; cursor = .work(id) } }
        withAnimation(Motion.step) { if page != .home, w.done, w.doneOn != today { page = .home }; if let d = w.due, page == .week || page == .month { shownDay = d }; if !stands(w) { unfolded = w.done || page != .home ? usual(place(w)) : usual(.semester(w.term)) }; open = id; cursor = .work(id) }
    }
    // One step back from wherever she is: the file, the open deadline, the microphone, the typed line, the unfolded line, the page. A list waits until she decides about it.
    func back() {
        if carrying != nil { withAnimation(Motion.flow) { letGo() } }
        else if viewing != nil { withAnimation(Motion.fade) { viewing = nil } }
        else if open != nil { withAnimation(Motion.step) { open = nil } }
        else if talk != nil { endTalk() }
        else if blank != nil { withAnimation(Motion.step) { blank = nil } }
        else if !draft.isEmpty { clear() }
        else if sifting != nil, cursor == nil { sift(nil) }
        else if let p = unfolded { withAnimation(Motion.step) { unfolded = above(p); cursor = cursor == nil ? nil : .line(p) } }
        else if cursor != nil { withAnimation(Motion.flow) { cursor = nil } }
        else if page != .home { show(.home) }
    }
    // After a change, a deadline that moved to another line is no longer open, and a line that went away is no longer unfolded
    private func tidy() {
        if let id = open, !isNew(id) { if let w = settling[id] ?? work(id) { if !stands(w) { open = nil } } else { open = nil } }
        if viewing != nil, attachment(viewing) == nil { viewing = nil }
        if let p = unfolded, page != .home ? !written.contains(where: { place($0) == p }) : !stands(p) { unfolded = nil }
    }

    private func stands(_ p: Place) -> Bool {
        switch p {
        case .semester(let t), .adding(let t): terms.contains { $0.id == t }
        case .subject(let name, let t): name.isEmpty ? (items + batch).contains { $0.term == t && $0.subject.isEmpty } : subject(name, t) != nil
        default: true
        }
    }

    // With the list that is about to go, undoing brings that back too. What changes in the planner also changes in the copy that waits, or adding the list would take it back.
    func change(_ message: String?, list: Bool = false, waiting: ((inout Work) -> Void)? = nil, _ body: (inout [Work]) -> Void) {
        // A note that is still being written is a step of its own
        endNote(); var step = Step(items: items, batch: list ? batch : nil, aside: list ? aside : nil, erased: list ? erased : nil, lessons: lessons, says: message); let at = history.count; history.append(step)
        withAnimation(Motion.flow) {
            body(&items)
            if !list, !batch.isEmpty {
                let had = Dictionary(step.items.map { ($0.id, $0) }) { $1 }, has = Dictionary(items.map { ($0.id, $0) }) { $1 }
                for w in batch { var now = w; if let old = had[w.id], let new = has[w.id] { now.follow(new, since: old) }; waiting?(&now); if now != w { step.copies.append((w, now)); rewrite(now) } }
                history[at] = step
            }
            tidy()
        }
        if let message { say(message) }
    }
    func say(_ text: String, undo: Bool = true) {
        let t = Toast(text: text, undo: undo); withAnimation(Motion.fade) { toast = t }
        AccessibilityNotification.Announcement(text).post()
        Task { @MainActor in try? await Task.sleep(for: .seconds(6)); if toast?.id == t.id { withAnimation(Motion.fade) { toast = nil } } }
    }
    func recordSpoken(_ deltas: [WorkDelta]) {
        guard !deltas.isEmpty else { return }
        history.append(Step(items: items, whole: true, spokenOrder: true, deltas: deltas))
    }
    func dropTopSpoken() { if history.last?.spokenOrder == true { history.removeLast() } }
    private func revertDeltas(_ deltas: [WorkDelta]) -> Bool {
        var changed = false
        for d in deltas {
            if let was = d.before {
                if let i = batch.firstIndex(where: { $0.id == d.id }) {
                    if let after = d.after {
                        var cur = batch[i]; cur.follow(was, since: after)
                        if cur != batch[i] { rewrite(cur); changed = true }
                    } else if batch[i] != was {
                        rewrite(was); changed = true
                    }
                } else {
                    batch.append(was); tally.out.remove(d.id); tally.mine[was.id] = was; changed = true
                }
            } else if let i = batch.firstIndex(where: { $0.id == d.id }) {
                batch.remove(at: i); changed = true
            }
            if d.wasErased != erased.contains(d.id) {
                if d.wasErased { erased.insert(d.id) } else { erased.remove(d.id) }
                changed = true
            }
        }
        return changed
    }
    func undo() {
        guard talk?.stage != .ending else { return }; endNote()
        if history.last?.spokenOrder == true {
            let last = history.removeLast()
            if !said.isEmpty { said.removeLast() }
            let didUnsay = canUndoSaid && unsay()
            settling = [:]
            let patched = withAnimation(Motion.flow) { revertDeltas(last.deltas) }
            if !didUnsay || patched { tally.commit(list: batch, erased: erased) }
            toast = nil; tidy()
            return
        }
        if talk != nil || !batch.isEmpty, let n = said.last, history.count <= n, unsay() { return }
        guard let last = history.popLast() else { return }; said = said.map { min($0, history.count) }
        settling = [:]; withAnimation(Motion.flow) { lessons = last.lessons ?? lessons; items = last.items; terms = last.terms ?? terms; lead = last.lead ?? lead; for c in last.copies { if var w = batch.first(where: { $0.id == c.was.id }) { w.follow(c.was, since: c.now); rewrite(w) } }; if let b = last.batch { restore(b, last) }; if let r = last.renamed { unname(r) }; justAdded.formIntersection(items.map(\.id)); toast = nil; tidy() }
        // Behind a list the planner changes unseen
        if !batch.isEmpty, last.batch == nil, let what = last.says { say("Undid: \(what)", undo: false) }
    }
    // Takes back the newest order. False once none is left, and then her own steps go on.
    @discardableResult func unsay() -> Bool {
        guard canUndoSaid else { return false }
        let n = tally.undone.count, told = understoodLast; undoing = true; defer { undoing = false }
        guard undoSaid(), tally.undone.count > n else { understoodLast = told; return false }
        // One sentence can hold several orders, so the oldest mark stays
        if said.count > 1 { said.removeLast() }; return true
    }
    // Only the name goes back. What was said about the subject since then stays.
    private func unname(_ r: Renamed) {
        if let i = renamed.lastIndex(of: r) { renamed.remove(at: i) }
        else if talk != nil { renamed.append(Renamed(from: r.to, to: r.from, term: r.term)) }
        tally.follow(renamed)
        if unfolded == .subject(r.to, r.term) { unfolded = .subject(r.from, r.term) }
        for w in batch where w.term == r.term && w.subject == r.to { var w = w; w.subject = r.from; rewrite(w) }
    }
    // Changes to semesters and subjects, undone like any other
    func arrange(_ message: String?, _ body: (inout [Term], inout [Work]) -> Void) {
        var t = terms, w = items; body(&t, &w); let old = terms
        // A name that changed in its place: what waits is renamed too, so nothing of the list goes
        let name = zip(old, t).lazy.compactMap { a, b in a.id == b.id && a.subjects.count == b.subjects.count ? zip(a.subjects, b.subjects).first { $0.name != $1.name }.map { Renamed(from: $0.name, to: $1.name, term: a.id) } : nil }.first
        change(message, list: name == nil && batch.contains { b in !b.subject.isEmpty && !t.contains { $0.id == b.term && $0.subjects.contains { $0.name == b.subject } } }) { $0 = w }; history[history.count - 1].terms = old; history[history.count - 1].renamed = name; withAnimation(Motion.flow) { terms = t }
    }
    private func restore(_ b: [Work], _ last: Step) {
        let ids = Set(b.map(\.id)), since = last.whole ? [] : batch.filter { !ids.contains($0.id) }
        if last.whole { tally.out.formUnion(batch.map(\.id)) }
        erased = (last.erased ?? []).union(erased.intersection(since.map(\.id))); batch = b + since; aside = last.aside ?? aside; tally.out.subtract(ids)
    }
    // A waiting deadline changed by hand, which counts for what she says next
    private func rewrite(_ w: Work) { if let i = batch.firstIndex(where: { $0.id == w.id }) { batch[i] = w; tally.mine[w.id] = w } }
    func edit(_ id: UUID, _ message: String? = nil, _ body: (inout Work) -> Void) {
        endNote(); if let w = batch.first(where: { $0.id == id }) { var now = w; body(&now); return change(nil, waiting: { if $0.id == id { $0 = now } }) { _ in } }
        change(message) { if let i = $0.firstIndex(where: { $0.id == id }) { body(&$0[i]) } }
    }
    // The sheet waits until she stops ticking before it closes up
    private func hold(_ w: Work) {
        settling[w.id] = settling[w.id] ?? w; beat += 1; let mine = beat
        Task { @MainActor in try? await Task.sleep(for: .seconds(1)); if beat == mine { withAnimation(Motion.step) { settling = [:]; tidy() } } }
    }
    // A note is saved as it is typed; leaving it makes the whole change one step that can be undone
    private var unwritten: Work?
    var jotting = false
    func beginNote(_ w: Work) { if unwritten == nil { unwritten = w } }
    func endNote() { jotting = false; guard let old = unwritten else { return }; unwritten = nil; guard let w = work(old.id), w.note != old.note else { return }
        if isNew(w.id) { var was = w; was.note = old.note; history.append(Step(items: items, copies: [(was, w)])) } else { history.append(Step(items: items.map { var x = $0; if x.id == old.id { x.note = old.note }; return x })) }
    }
    func jot(_ c: String) {
        guard let w = work(open) else { return }
        beginNote(w); let gap = jotting || w.note.last?.isWhitespace ?? true ? "" : " "; note(w.id, w.note + gap + c); jotting = true
    }
    func note(_ id: UUID, _ text: String) {
        guard let w = work(id), w.note != text else { return }; beginNote(w)
        if let i = batch.firstIndex(where: { $0.id == id }) { batch[i].note = text; tally.mine[id] = batch[i] } else if let i = items.firstIndex(where: { $0.id == id }) { items[i].note = text }
    }
    func setStatus(_ w: Work, _ s: String) {
        let done = complete.contains(s), turned = done != w.done, waits = isNew(w.id), day = today; if turned, !waits { hold(w) }
        func set(_ x: inout Work) { if x.id == w.id { x.turn(to: s, on: day) } }
        // Done is done: it does not wait until the list is added
        change(turned ? done ? "Marked as done" : "Put back" : nil, waiting: waits ? set : nil) { if turned || !waits { for i in $0.indices { set(&$0[i]) } } }
    }
    func tick(_ w: Work) { setStatus(w, w.done ? w.before ?? "Not Started" : "Passed") }
    func tickAll(_ all: [Work]) {
        let ids = Set(all.map(\.id)); all.forEach(hold)
        change("Marked \(spelled(all.count)) as done") { for i in $0.indices where ids.contains($0[i].id) { $0[i].turn(to: "Passed", on: today) } }
    }
    func start(_ w: Work) {
        if isBound(w) { return stays(w) }; if w.status == "In Progress" { return say("It is in progress already", undo: false) }
        edit(w.id, "Under Start early, in progress") { $0.status = "In Progress"; $0.doneOn = nil }
    }
    // Due today or late, it cannot leave Today
    func isBound(_ w: Work) -> Bool { w.due.map { days($0) <= 0 } ?? false }
    private func stays(_ w: Work) { say(w.due == today ? "It is due today, so it stays" : "It is past its date, so it stays", undo: false) }
    // Takes a deadline out of Start early. One that is close to its date comes back tomorrow.
    func rest(_ w: Work) {
        if isBound(w) { return stays(w) }
        let soon = isClose(w), n = soon ? days(w.due!) - 1 : leadDays(w)
        edit(w.id, w.due.map { "Off Start early until \(longDay($0.adding(-n)))" } ?? "Off Start early") { if $0.status == "In Progress" { $0.status = "Not Started" }; if soon { $0.lead = n } }
    }
    func move(_ id: UUID, to d: Date?) {
        edit(id, d.map { "Moved to \($0.says("EEEE, MMMM d"))" } ?? "Date removed") { $0.due = d; $0.loose = "" }
    }
    // A light tap in the trackpad says that another line is under the pointer
    func pass(over p: Place?) { if p != landing { withAnimation(Motion.fade) { landing = p }; NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) } }
    func letGo() { carrying = nil; landing = nil; reach = nil; drift = 0 }
    // Let go over a band: a day gives its date, Today means now, a subject takes it over
    func land(_ w: Work) {
        defer { letGo() }
        guard carrying == w.id, let p = landing, p != place(w) else { return }
        switch p {
        case .today: start(w)
        case .day(let d): move(w.id, to: d)
        case .undated: move(w.id, to: nil)
        case .done: tick(w)
        case .subject(let s, let t): edit(w.id, "Moved to \(s.isEmpty ? "no subject" : s)") { $0.subject = s; $0.term = t }
        default: break
        }
    }
    func remove(_ w: Work) {
        // Deleting what is to be deleted already does not keep it
        if isNew(w.id) { return erased.contains(w.id) ? say("\u{201C}\(w.heading)\u{201D} will be deleted with the list", undo: false) : leaveOut(w) }
        cursor = nil; change("Deleted \u{201C}\(w.heading)\u{201D}") { $0.removeAll { $0.id == w.id } }
    }
    // What the sheet has already is changed or deleted, everything else is new
    func add(_ new: [Work], list: Bool = false) {
        guard let one = new.first else { return }
        let had = Set(items.map(\.id)), gone = Set(new.map(\.id)).intersection(erased), kept = new.filter { !gone.contains($0.id) }, fresh = kept.filter { !had.contains($0.id) }
        let several = [("added", fresh.count), ("changed", kept.count - fresh.count), ("deleted", gone.count)].filter { $0.1 > 0 }.map { "\($0.0) \(spelled($0.1))" }.joined(separator: ", ").raised
        let single = gone.contains(one.id) ? "Deleted \u{201C}\(one.heading)\u{201D}" : had.contains(one.id) ? "Changed \u{201C}\(one.heading)\u{201D}" : one.done ? "Added as done" : isBound(one) ? "Added under Today" : one.due.map { "Added to \($0.says("EEEE, MMMM d"))" } ?? "Added without a date"
        change(new.count == 1 ? single : kept.isEmpty ? several : "\(several): \(whereabouts(kept))", list: list) { all in
            all.removeAll { gone.contains($0.id) }
            for w in kept { if let i = all.firstIndex(where: { $0.id == w.id }) { all[i] = w } else { all.append(w) } }
        }
        justAdded.formUnion(fresh.map(\.id)); erased = list ? [] : erased.subtracting(gone)
    }

    // Her sheet as it was converted, which is also where a reset returns to
    static var imported: [Work] { Bundle.main.url(forResource: "work", withExtension: "json").flatMap { try? Backup.read($0).items } ?? [] }
    var backup: Backup { Backup(saved: Date(), items: items, terms: terms, lead: lead, waiting: batch.isEmpty ? nil : batch, erasing: erased.isEmpty ? nil : Array(erased), lessons: lessons.isEmpty ? nil : lessons) }
    private func open(_ file: URL) {
        do {
            let b = try Backup.read(file); items = b.fullItems; terms = b.fullTerms; lead = b.fullLead; batch = b.waiting ?? []; erased = Set(b.erasing ?? []); lessons = b.lessons ?? []
        } catch Backup.Trouble.newer {
            problem = "Your saved work was made by a newer version of the app, so nothing new will be saved until you update. Update the app, then open it again."
        } catch {
            // The unreadable file is set aside before anything new is saved over it
            let dir = file.deletingLastPathComponent(), base = "Unreadable \(Date().says("yyyy-MM-dd HHmmss"))"
            var aside = dir.appending(path: "\(base).json"), n = 2
            while FileManager.default.fileExists(atPath: aside.path) { aside = dir.appending(path: "\(base)-\(n).json"); n += 1 }
            let kept = (try? FileManager.default.moveItem(at: file, to: aside)) != nil
            problem = "Your saved work could not be read, so this is your sheet as it was imported. " + (kept ? "The old file is kept as \u{201C}\(aside.lastPathComponent)\u{201D} in \(dir.path). If you have a backup, restore it from the File menu." : "The old file could not be moved, so nothing new will be saved until you restart the app.")
        }
    }
    func restore(_ b: Backup) throws { replace(try bringFiles(of: b), terms: b.fullTerms, lead: b.fullLead, with: b, list: try bringFiles(of: b, for: b.waiting ?? []), "Restored \(count(b.items.count))") }
    func reset() { replace(Store.imported, terms: Term.complete(terms, for: Store.imported), lead: lead, "Back to your imported sheet") }
    private func replace(_ new: [Work], terms t: [Term], lead l: [String: Int], with b: Backup? = nil, list: [Work] = [], _ message: String) {
        open = nil; cursor = nil; dating = nil; viewing = nil; unfolded = nil; settling = [:]
        // End any active talk and replace tally before changing data so no in-flight reading applies pre-restore orders
        let prevStage = talk?.stage, prevEars = ears, prevOpening = tally.opening
        tally = Tally(list, erased: Set(b?.erasing ?? []))
        if let prevStage {
            talk = nil; spoken = nil
            // Only .listening has no task already closing the mic; .opening and .ending close it once in prevOpening
            tally.opening = prevStage == .listening ? Task { @MainActor in await prevOpening?.value; _ = await prevEars?.close() } : prevOpening
        }
        said = []; renamed = []
        let old = Step(items: items, terms: terms, lead: lead, batch: batch, aside: aside, erased: erased, lessons: lessons, whole: true)
        history.append(old)
        withAnimation(Motion.flow) {
            // A backup brings the list that waited in it. One without corrections is from before there were any, so hers stay.
            if let b { lessons = b.lessons ?? lessons }
            erased = Set(b?.erasing ?? []); batch = list; aside = Aside(); understoodLast = ""; question = ""
            terms = t; lead = l; items = new; tidy()
        }
        say(message)
    }
    func count(_ n: Int) -> String { "\(n) \(n == 1 ? "deadline" : "deadlines")" }
}

// Reads one typed line. Tokens are the words it understood, so the field can show them.
struct Reading { var work: Work; var tokens: [Range<String.Index>] = []; var hasSubject = false, hasType = false, hasDate = false, hasPriority = false }
private enum ReadRegex {
    static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    static let week = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
    static let tagalog = ["linggo", "lunes", "martes", "miyerkules", "huwebes", "biyernes", "sabado"]
    static let parts: [(String, NSRegularExpression)] = ["RLE", "LEC", "Lab"].map { ($0, word($0)) }
    static let kinds: [(String, NSRegularExpression)] = [
        ("Test", "long test|quiz|test"), ("Exam", "exam"), ("Retdem", "retdem|return demo"),
        ("Assignment", "assignment|homework|hw"), ("Reporting", "reporting|report"),
        ("RDR", "rdr"), ("Project", "project"), ("Activity", "activity")
    ].map { ($0.0, word($0.1)) }
    static let priorities: [(String, NSRegularExpression)] = ["Very High", "Very Low", "High", "Low", "Medium"].map { ($0, word($0)) }
    static let monthDay = word("(?:\(months.joined(separator: "|")))[a-z]*\\.? \\d{1,2}")
    static let todayRx = word("today|ngayon|mamaya")
    static let tomorrowRx = word("\(grown("tomorrow"))|tmrw|bukas")
    static let weekRx = word(week.map { grown($0) }.joined(separator: "|"))
    static let tagalogRx = word(tagalog.joined(separator: "|"))
    static let hourRx = word(hour)
    static let clockedRx = try! NSRegularExpression(pattern: "(?i)^\(hour)$")
    static func word(_ p: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: "(?i)(?<![A-Za-z0-9])(?:\(p))(?![A-Za-z0-9])")
    }
    struct SubjectEntry { let term: Term; let subject: Subject; let regex: NSRegularExpression }
    private static let subjectCache = OSAllocatedUnfairLock<[(terms: [Term], entries: [SubjectEntry])]>(initialState: [])
    static func subjects(for terms: [Term]) -> [SubjectEntry] {
        if let hit = subjectCache.withLock({ list in list.first(where: { $0.terms == terms })?.entries }) {
            return hit
        }
        var out: [SubjectEntry] = []
        for t in terms.reversed() {
            for s in t.subjects {
                let p = ([s.name] + s.short).map(NSRegularExpression.escapedPattern).joined(separator: "|")
                out.append(SubjectEntry(term: t, subject: s, regex: word(p)))
            }
        }
        let frozenOut = out
        subjectCache.withLock { list in
            list.removeAll { $0.terms == terms }
            list.insert((terms, frozenOut), at: 0)
            if list.count > 4 { list.removeLast() }
        }
        return frozenOut
    }
    private static let dynamicCache: NSCache<NSString, NSRegularExpression> = {
        let c = NSCache<NSString, NSRegularExpression>()
        c.countLimit = 256
        return c
    }()
    static func cachedWord(_ p: String) -> NSRegularExpression {
        let key = p as NSString
        if let r = dynamicCache.object(forKey: key) { return r }
        let r = word(p)
        dynamicCache.setObject(r, forKey: key)
        return r
    }
}
func read(_ line: String, today: Date, terms: [Term] = Term.standard) -> Reading {
    var r = Reading(work: Work(title: "", subject: "")); var word = ""
    let fullRange = NSRange(location: 0, length: line.utf16.count)
    func find(_ rx: NSRegularExpression) -> Range<String.Index>? {
        let m = rx.rangeOfFirstMatch(in: line, range: fullRange)
        guard m.location != NSNotFound, let range = Range(m, in: line), !r.tokens.contains(where: { $0.overlaps(range) }) else { return nil }
        r.tokens.append(range); return range
    }
    r.work.term = terms.last?.id ?? 11
    func take(_ s: Subject, _ t: Term) { r.work.subject = s.name; r.work.term = t.id; r.hasSubject = true }
    for entry in ReadRegex.subjects(for: terms) {
        if find(entry.regex) != nil { take(entry.subject, entry.term); break }
    }
    for (p, rx) in ReadRegex.parts where r.work.part.isEmpty { if find(rx) != nil { r.work.part = p } }
    for (t, rx) in ReadRegex.kinds { if !r.hasType, let m = find(rx) { r.work.type = t; r.hasType = true; word = String(line[m]) } }
    for (p, rx) in ReadRegex.priorities { if !r.hasPriority, find(rx) != nil { r.work.priority = p; r.hasPriority = true } }
    if let m = find(ReadRegex.monthDay) {
        let t = line[m].lowercased(), mo = ReadRegex.months.firstIndex { t.hasPrefix($0) }! + 1, d = Int(t.split(separator: " ").last!)!
        let y = cal.component(.year, from: today), a = day(y, mo, d), due = a < today ? day(y + 1, mo, d) : a
        // February 29 is not in every year. A day that does not exist is no date, and its words stay.
        if cal.component(.day, from: due) == d, cal.component(.month, from: due) == mo { r.work.due = due; r.hasDate = true } else { r.tokens.removeLast() }
    } else if find(ReadRegex.todayRx) != nil { r.work.due = today; r.hasDate = true }
    else if find(ReadRegex.tomorrowRx) != nil { r.work.due = today.adding(1); r.hasDate = true }
    else if let m = find(ReadRegex.weekRx) {
        let i = ReadRegex.week.firstIndex { $0.hasPrefix(line[m].lowercased()) }! + 1, n = (i - cal.component(.weekday, from: today) + 7) % 7
        r.work.due = today.adding(n == 0 ? 7 : n); r.hasDate = true
    }
    if !r.hasDate, let m = find(ReadRegex.tagalogRx) {
        let n = (ReadRegex.tagalog.firstIndex(of: line[m].lowercased())! + 1 - cal.component(.weekday, from: today) + 7) % 7
        r.work.due = today.adding(n == 0 ? 7 : n); r.hasDate = true
    }
    if let m = find(ReadRegex.hourRx) { r.work.time = clocked(String(line[m])) }
    // "pharma" is enough for Pharmacology, as long as only one subject of the newest semester has a word that starts that way.
    // Words half of her subjects could have say nothing about which one is meant.
    if !r.hasSubject, let t = terms.last {
        for w in Set(line.split { !$0.isLetter }.filter { $0.count > 3 }.map { $0.lowercased() }.filter { !["nursing", "nurse", "health", "care"].contains($0) }).sorted(by: { line.range(of: $0, options: .caseInsensitive)!.lowerBound < line.range(of: $1, options: .caseInsensitive)!.lowerBound }) where !r.hasSubject {
            let fits = t.subjects.filter { $0.name.lowercased().split { !$0.isLetter }.contains { $0.hasPrefix(w) } }
            if fits.count == 1, find(ReadRegex.cachedWord(w)) != nil { take(fits[0], t) }
        }
    }
    var rest = line; for t in r.tokens.sorted(by: { $0.lowerBound > $1.lowerBound }) { rest.removeSubrange(t) }
    var words = rest.split(separator: " "); let joining: Set<String> = ["on", "by", "due", "at", "this", "sa", "ng"]
    while let w = words.last, joining.contains(w.lowercased()) { words.removeLast() }
    while let w = words.first, joining.contains(w.lowercased()) { words.removeFirst() }
    rest = words.joined(separator: " ").replacingOccurrences(of: " ,", with: ",").replacingOccurrences(of: " :", with: ":").trimmingCharacters(in: CharacterSet(charactersIn: " ,.:;-"))
    let title = rest.isEmpty ? word : rest
    r.work.title = title.prefix(1).uppercased() + title.dropFirst()
    // A paper or a worksheet keeps its name and still has a type
    if !r.hasType, let k = Sorter.kind(of: title) { r.work.type = k.type; if let at = line.range(of: k.word, options: .caseInsensitive) { r.tokens.append(at) } }
    return r
}
private let hour = "\\d{1,2}(?::\\d{2})? ?(?:am|pm)"
// "8am" is kept as "8:00 AM", the way her sheet writes it. Other words for a time stay as they are.
func clocked(_ s: String) -> String {
    guard ReadRegex.clockedRx.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) != nil else { return s }
    let n = s.dropLast(2).trimmingCharacters(in: .whitespaces); return "\(n.contains(":") ? n : n + ":00") \(s.suffix(2).uppercased())"
}
// "tue", "tues" and "tuesday" all match, so a date never flickers while it is being typed
private func grown(_ word: String) -> String { word.prefix(3) + word.dropFirst(3).reversed().reduce("") { "(?:\($1)\($0))?" } }
