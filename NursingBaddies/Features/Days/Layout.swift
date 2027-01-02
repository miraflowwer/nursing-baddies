import AppKit

// Where everything stands, as plain numbers. Nothing is drawn here, so it can be checked without a window.

// One line of the sheet, named by what stands on it
enum Place: Hashable {
    case today, day(Date), undated, done, week(Date), span, years
    // The totals and the names of the columns
    case totals, headings
    case semester(Int), subject(String, Int), adding(Int), next(Int)
    case hits(finished: Bool), new
}
// Where the keyboard can stand: on a line, or on one deadline of the unfolded line
enum Stop: Hashable { case line(Place), work(UUID) }

// The columns every line shares, decided once by the size of the window
struct Grid: Equatable {
    // The top row of the window, and how far the names in it stay away from the window's buttons
    static let bar: CGFloat = 52, lights: CGFloat = 96, most: CGFloat = 1240, gap: CGFloat = 16, hang: CGFloat = 28
    // Sizes of type: the name of a semester, an open title, a folded one, the words beside it, and the small second row
    static let total: CGFloat = 32, head: CGFloat = 20, title: CGFloat = 17, folded: CGFloat = 15, text: CGFloat = 14, small: CGFloat = 13, date: CGFloat = 19
    // From one row of type to the next, in a title, among the facts and in a note
    static let leading: CGFloat = 23, step: CGFloat = 20, note: CGFloat = 18
    // From the top of a deadline to its first baseline
    static let base: CGFloat = 21
    // How high a row of commands is
    static let row: CGFloat = 24
    let width: CGFloat, height: CGFloat
    // How far a typed line that wraps pushes the sheet down
    var lift: CGFloat = 0
    var wide: CGFloat { min(max((width - 820) / 380, 0), 1) }
    private var tall: CGFloat { min(max((height - 600) / 160, 0), 1) }
    var left: CGFloat { max(28 + 12 * wide, (width - Grid.most) / 2).rounded() }
    var right: CGFloat { width - left }
    // After the number come the name, the titles, the subject and the date
    var name: CGFloat { left + (66 + 14 * wide).rounded() }
    var title: CGFloat { left + (182 + 34 * wide).rounded() }
    var subject: CGFloat { (title + (right - title) * (0.48 + 0.01 * wide)).rounded() }
    var due: CGFloat { (title + (right - title) * (0.83 - 0.035 * wide)).rounded() }
    // The line she writes on is the largest thing in the window. Under it lies the rule from which the sheet hangs.
    var pen: CGFloat { (30 + 12 * wide).rounded() }
    var line: CGFloat { (Grid.bar + 4 + 16 * tall + pen * Ruler.capital).rounded() }
    var top: CGFloat { (line + 12 + 10 * tall).rounded() + lift }
    // The number of an open day, large enough to find and well below the line she writes on
    var number: CGFloat { (28 + 4 * wide).rounded() }
    var fold: CGFloat { (40 + 6 * tall).rounded() }
    var inset: CGFloat { (14 + 3 * tall).rounded() }
    static let foot: CGFloat = 40
    // Between two commands. Those of a deadline under Today fit one row in the smallest window too.
    var apart: CGFloat { (12 + 6 * wide).rounded() }
}

// Measures words in the type they are drawn with
enum Ruler {
    // How far the system's type reaches above its baseline, how high its capitals are, and one row of it, as parts of its size
    static let ascent: CGFloat = 0.952, capital: CGFloat = 0.705, natural: CGFloat = 1.193
    static func top(_ size: CGFloat, on baseline: CGFloat) -> CGFloat { baseline - size * ascent }
    // The top of a row of small words that stand in its middle
    static func flow(_ row: CGFloat, on baseline: CGFloat) -> CGFloat { baseline - row / 2 - Grid.small * (ascent - natural / 2) }
    // How many rows pieces take that are set one after another
    static func lines(_ widths: [CGFloat], _ space: CGFloat, _ room: CGFloat) -> Int { var x: CGFloat = 0, n = 1; for w in widths { if x > 0, x + w > room { x = 0; n += 1 }; x += w + space }; return n }
    static func tracking(_ size: CGFloat) -> CGFloat { -0.018 * size * min(max((size - 15) / 10, 0), 1) }
    private final class RulerKey: NSObject {
        let size: CGFloat, room: CGFloat, text: String
        init(_ size: CGFloat, _ room: CGFloat, _ text: String) { self.size = size; self.room = room; self.text = text }
        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? RulerKey else { return false }
            return size == other.size && room == other.room && text == other.text
        }
        override var hash: Int {
            var h = Hasher(); h.combine(size); h.combine(room); h.combine(text); return h.finalize()
        }
    }
    private static let known: NSCache<RulerKey, NSNumber> = { let c = NSCache<RulerKey, NSNumber>(); c.countLimit = 2000; return c }()
    private static let fontLock = NSLock()
    private static var fonts: [CGFloat: NSFont] = [:]
    private static func font(_ size: CGFloat) -> NSFont {
        fontLock.lock(); defer { fontLock.unlock() }
        if let f = fonts[size] { return f }
        let f = NSFont.systemFont(ofSize: size); fonts[size] = f; return f
    }
    private static func once(_ key: RulerKey, _ find: () -> CGFloat) -> CGFloat {
        if let n = known.object(forKey: key) { return CGFloat(n.doubleValue) }
        let n = find(); known.setObject(NSNumber(value: Double(n)), forKey: key); return n
    }
    private static func styled(_ s: String, _ size: CGFloat) -> NSAttributedString { NSAttributedString(string: s, attributes: [.font: font(size), .kern: tracking(size)]) }
    static func width(_ s: String, _ size: CGFloat) -> CGFloat { once(RulerKey(size, -1, s)) { ceil(styled(s, size).size().width) } }
    static func rows(_ s: String, _ size: CGFloat, _ room: CGFloat, most: Int) -> Int {
        let high = once(RulerKey(size, room, s)) { styled(s, size).boundingRect(with: NSSize(width: room - 2, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading]).height }
        return min(max(Int((high / (size * natural)).rounded()), 1), most)
    }
}

// The place and form of one deadline
struct Spot: Equatable {
    // Named on a folded line, a row of a table, open to be changed, or in a day of a week
    enum Form { case folded, full, open, cell }
    var form = Form.full; let on: Place; var x: CGFloat = 0, y: CGFloat = 0, width: CGFloat = 0, height: CGFloat = 0
    // Its first baseline, the room its title has and the rows it takes there
    var base = Grid.base, words: CGFloat = 0, rows = 1, comma = false
    // Titles that do not fit a folded line wait behind the first one, unseen. Finished ones, and those beside one being typed, are soft.
    var shown = true, quiet = false, cells = Cells(), turn = 0
    // In a table: which columns it has, how far its row reaches to the left of the title, and the rows under that
    var kind = Columns.Kind.list, lead: CGFloat = 0, unders = 0
    var size: CGFloat { form == .cell ? Grid.small : Grid.folded }
}

// Everything on the sheet that is not a deadline
struct Row: Identifiable, Equatable {
    // Folded to one line, open to write a name on, a band over its table, and what stands between them
    enum Form { case folded, open, band, totals, line, headings, week, years }
    let id: Place; var form = Form.folded, number = ""; let name: String; var under: [String] = []
    // With nothing to do on it, and about to take a deadline
    var quiet = false, taking = false
    var y: CGFloat = 0, height: CGFloat = 0, base: CGFloat = 0, x: CGFloat = 0, width: CGFloat = .infinity
    // Beside the titles of a folded line: how many more there are, their subject and their time
    var rest = "", restAt: CGFloat = 0, subject = "", due = ""
    // A sentence among the deadlines: that nothing is left, or what else belongs to this line
    var says = "", saysAt: CGFloat = 0, empty = false
    // Under a list of new deadlines: what needed no line of its own
    var more: [String] = [], moreAt: CGFloat = 0
    // On a band: its columns, the words beside its name, where a new row is written, and what can be started early with how many more there are
    var kind = Columns.Kind.list, detail = "", blankAt: CGFloat = 0, early: [UUID] = [], earlyMore: [UUID] = [], earlyAt: CGFloat = 0, stops = false
    var spoken = "", turn = 0
}

// Where a day stands in a week, so a deadline can be let go there
struct Slot: Equatable { let day: Date, frame: CGRect }
struct Plan: Equatable {
    // The days of the weeks on show, and where the front sheet ends
    var slots: [Slot] = [], edge: CGFloat?
    var rows: [Row] = [], lines: [UUID: Spot] = [:], order: [UUID] = [], stops: [Stop] = [], height: CGFloat = 0
    // Everything is put down in the order it is read
    private var turns = 0
    mutating func put(_ r: Row) { turns += 1; rows.append(r); rows[rows.count - 1].turn = turns; if r.form == .folded || r.stops { stops.append(.line(r.id)) } }
    mutating func put(_ id: UUID, _ s: Spot) { turns += 1; lines[id] = s; lines[id]!.turn = turns; order.append(id); if s.form != .folded { stops.append(.work(id)) } }
    func row(_ p: Place) -> Row? { rows.first { $0.id == p } }
    // The line at a height on the sheet
    func row(at y: CGFloat) -> Row? { rows.first { y >= $0.y && y < $0.y + $0.height } }
    // A day in a week, or the line there
    func place(at p: CGPoint) -> Place? { slots.first { $0.frame.contains(p) }.map { .day($0.day) } ?? rows.first { p.y >= $0.y && p.y < $0.y + $0.height && p.x >= $0.x && p.x < $0.x + $0.width }?.id }
    // What stands under the pointer
    func stop(at p: CGPoint, _ g: Grid) -> Stop? {
        if let id = order.first(where: { id in let s = lines[id]!; return s.form != .folded && s.shown && p.x >= s.x - s.lead && p.x < s.x + s.width && p.y >= s.y && p.y < s.y + s.height }) { return .work(id) }
        return p.x >= 0 && p.x < g.width ? place(at: p).map { .line($0) } : nil
    }
    // Where the caret stands before a line or a deadline
    func point(_ s: Stop?, _ g: Grid) -> CGPoint? {
        switch s {
        case .work(let id): lines[id].flatMap { $0.form == .folded ? nil : CGPoint(x: $0.x - $0.lead - ($0.lead > 0 ? 11 : 6), y: $0.y + $0.base) }
        case .line(let p): row(p).map { CGPoint(x: max($0.x, g.left) - 11, y: $0.y + $0.base) }
        case nil: nil
        }
    }
}

// How tall an open deadline turned out to be below its title
struct Tall: Equatable { let id: UUID; var left: CGFloat? }

// Puts the lines down, one below the other
struct Compositor {
    // So many titles wait unseen behind a folded line, ready to travel when it opens. Any further ones appear where they are going.
    static let behind = 6
    // And so many rows of a sentence under the list
    static let told = 3
    let s: Store, g: Grid, fresh: Set<UUID>, tall: Tall?
    var y: CGFloat, p = Plan()

    // A folded line names as many of its deadlines as fit and counts the others, and those of its day that are listed under Today
    mutating func fold(_ line: Row, _ works: [Work], to end: CGFloat? = nil, now: Int = 0) {
        var r = line; r.y = y; r.height = g.fold; r.base = (g.fold / 2 + Grid.folded * Ruler.capital / 2).rounded()
        let room = (end ?? g.subject) - Grid.gap - g.title, comma = Ruler.width(", ", Grid.folded), widths = works.map { Ruler.width($0.heading, Grid.folded) }
        func rest(_ n: Int) -> String { n + now == 0 ? "" : "and " + [n == 0 ? "" : "\(s.spelled(n)) more", now == 0 ? "" : "\(s.spelled(now)) under Today"].filter { !$0.isEmpty }.joined(separator: ", ") }
        func tail(_ n: Int) -> CGFloat { rest(n).isEmpty ? 0 : Ruler.width(rest(n), Grid.text) + 6 }
        var n = works.count
        while n > 1, widths.prefix(n).reduce(0, +) + CGFloat(n - 1) * comma + tail(works.count - n) > room { n -= 1 }
        let free = room - tail(works.count - n); var x: CGFloat = 0, spots: [(UUID, Spot)] = []
        for (i, w) in works.prefix(n + Compositor.behind).enumerated() {
            let shown = i < n, more = shown && i + 1 < n, wide = shown ? min(widths[i] + (more ? comma : 0) + 2, max(free - x, 40)) : widths[i] + 2, at = shown ? x : 0
            spots.append((w.id, Spot(form: .folded, on: r.id, x: g.title + at, y: y, width: wide, height: g.fold, base: r.base, words: wide, comma: more, shown: shown, quiet: w.done || r.taking && !fresh.contains(w.id))))
            if shown { x += widths[i] + (more ? comma : 0) }
        }
        if !works.isEmpty, n < works.count || now > 0 { r.rest = rest(works.count - n); r.restAt = min(x, free) + 6 }
        let names = works.prefix(6).map(\.heading).joined(separator: ", ")
        r.spoken = [r.spoken.isEmpty ? r.name : r.spoken, works.isEmpty ? r.rest : "\(s.count(works.count)): \(names)"].filter { !$0.isEmpty }.joined(separator: ". ")
        p.put(r); for (id, spot) in spots { p.put(id, spot) }
        y += r.height
    }

    // A line that is open to write a name on
    mutating func open(_ line: Row) {
        var r = line; r.form = .open; r.y = y; r.base = g.inset + Grid.base; r.height = r.base + Grid.step * 2 + 20; if r.spoken.isEmpty { r.spoken = r.name }
        p.put(r); y += r.height
    }
}

private struct PlanKey: Equatable {
    let items: [Work], batch: [Work], erased: Set<UUID>, justAdded: Set<UUID>
    let terms: [Term], lead: [String: Int], today: Date, page: Page
    let unfolded: Place?, open: UUID?, shownDay: Date?, year: Int?
    let settling: [UUID: Work], talkNil: Bool, aside: Aside, sieve: Sieve?, blank: Place?
    let question: String, understoodLast: String
    let grid: Grid, typed: Typed, tall: Tall?
}
private final class PlanEntry {
    let key: PlanKey, plan: Plan
    init(_ key: PlanKey, _ plan: Plan) { self.key = key; self.plan = plan }
}
private enum PlanCache {
    static let lock = NSLock()
    nonisolated(unsafe) static let table = NSMapTable<Store, PlanEntry>.weakToStrongObjects()
    static func get(_ s: Store, _ key: PlanKey) -> Plan? {
        lock.lock(); defer { lock.unlock() }
        guard let e = table.object(forKey: s), e.key == key else { return nil }
        return e.plan
    }
    static func set(_ s: Store, _ key: PlanKey, _ plan: Plan) {
        lock.lock(); defer { lock.unlock() }
        table.setObject(PlanEntry(key, plan), forKey: s)
    }
}

extension Store {
    // From this many on, late work can be ticked in one go
    static let pile = 3
    // What the Days page shows: open work, and what was finished today until the day ends. What a list would change stands on the list for now.
    var written: [Work] { let s = sifting; return items.filter { !isNew($0.id) && (!$0.done || $0.doneOn == today || settling[$0.id] != nil) }.map { settling[$0.id] ?? $0 }.filter { passes($0, s) } }

    func plan(_ g: Grid, _ t: Typed, tall: Tall? = nil) -> Plan {
        let key = PlanKey(
            items: items, batch: batch, erased: erased, justAdded: justAdded,
            terms: terms, lead: lead, today: today, page: page,
            unfolded: unfolded, open: open, shownDay: shownDay, year: year,
            settling: settling, talkNil: talk == nil, aside: aside, sieve: sieve, blank: blank,
            question: question, understoodLast: understoodLast,
            grid: g, typed: t, tall: tall
        )
        if let hit = PlanCache.get(self, key) { return hit }
        var c = Compositor(s: self, g: g, fresh: Set(t.ghosts.map(\.id)), tall: tall, y: g.top)
        // In front of the page she was on lies what is new
        if !batch.isEmpty { front(&c, t); shown(&c, []) }
        else if !t.hits.isEmpty { found(&c, t) }
        else { shown(&c, t.ghosts) }
        c.p.height = c.y + Grid.foot
        PlanCache.set(self, key, c.p)
        return c.p
    }

    private func shown(_ c: inout Compositor, _ ghosts: [Work]) {
        switch page { case .home: subjects(&c, ghosts); case .days: days(&c, ghosts); case .week: week(&c, ghosts); case .month: month(&c, ghosts) }
    }

    // What was found, then the same words as a new deadline
    private func found(_ c: inout Compositor, _ t: Typed) {
        let hits = t.hits.prefix(40).compactMap(work)
        for (finished, name) in [(false, "To do"), (true, "Finished")] {
            let works = hits.filter { $0.done == finished }; if !works.isEmpty { c.band(Row(id: .hits(finished: finished), name: name), works, .list) }
        }
        if !t.ghosts.isEmpty { c.band(Row(id: .new, name: "New"), t.ghosts, .list) }
    }
}
