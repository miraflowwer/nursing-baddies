import Foundation

// The columns of a table, in the order of her sheet. What the band above a row says already has no column.
struct Columns: Equatable {
    // Under a subject, under a day, or in a list of its own
    enum Kind { case subject, day, list }
    struct Span: Equatable { var x: CGFloat = 0, width: CGFloat = 0; var end: CGFloat { x + width } }
    var course = Span(), kind = Span(), title = Span(), weight = Span(), state = Span(), date: Span?, time: Span?, left: Span?, note: Span?
    static let high: CGFloat = 30, headings: CGFloat = 28, line: CGFloat = 30, pill: CGFloat = 21, sentence: CGFloat = 32, blank: CGFloat = 38
    // Above this width time and notes have columns of their own. The word that takes a deadline off a list needs this much.
    static let whole: CGFloat = 1080, removing: CGFloat = 54
    // The part of the free room that goes to the description, beside the notes
    static let share: CGFloat = 0.62
    var all: [Span] { [course, kind, title, weight, state] + [date, time, left, note].compactMap { $0 } }
    // The names over the columns
    var names: [(String, Span)] { [("Class", course), ("Type", kind), ("Description", title), ("Priority", weight), ("Status", state)] + [("Date", date), ("Time", time), ("Days left", left), ("Notes", note)].compactMap { n, s in s.map { (n, $0) } } }
}

extension Grid {
    func columns(_ k: Columns.Kind) -> Columns {
        let roomy = width >= Columns.whole, gap: CGFloat = roomy ? 12 : 10; var c = Columns(), x = left + Grid.hang
        func next(_ w: CGFloat) -> Columns.Span { let s = Columns.Span(x: x, width: w); x += w + gap; return s }
        c.course = next(k == .subject ? roomy ? 78 : 68 : roomy ? 190 : k == .day ? 140 : 124); c.kind = next(roomy ? 108 : 106)
        // What stands after the description is measured from the right
        let fixed: [CGFloat] = [98, roomy ? 104 : 100] + (k == .day ? [] : [92]) + (roomy ? [64] : []) + (k == .subject ? [70] : []) + (k == .list ? [Columns.removing] : [])
        let notes = roomy && k != .list, free = right - x - fixed.reduce(0) { $0 + $1 + gap } - (notes ? gap : 0)
        c.title = next((notes ? free * Columns.share : free).rounded(.down)); c.weight = next(fixed[0]); c.state = next(fixed[1])
        if k != .day { c.date = next(92) }; if roomy { c.time = next(64) }; if k == .subject { c.left = next(70) }; if notes { c.note = Columns.Span(x: x, width: right - x) }
        return c
    }
}

// What the columns of a deadline say, and what stands under its description
struct Cells: Equatable { var subject = "", kind = "", weight = "", state = "", due = "", time = "", left = "", note = "", remark = "", under = "" }

extension Store {
    func cells(_ w: Work, on p: Place, _ k: Columns.Kind, roomy: Bool = true) -> Cells {
        var c = Cells(subject: k == .subject ? w.part : w.course, kind: w.type, weight: w.priority, state: w.status, time: w.time), remarks: [String] = []
        // Beside the days left a date is a date. In a list "Tomorrow" says more.
        c.due = w.due.map { k == .list ? when($0) : $0.says(abs(days($0)) < 200 ? "EEE, MMM d" : "MMM d, yyyy") } ?? w.loose.raised
        let n = w.due.map(days) ?? 0, late = w.done || n >= 0 ? "" : "\(-n) \(n == -1 ? "day" : "days") late"
        c.left = w.done || w.due == nil ? "" : n < 0 ? late : n == 0 ? "Today" : "\(n) \(n == 1 ? "day" : "days")"
        if p == .new {
            if erased.contains(w.id) { remarks.append(Store.deleted) } else if let was = changed(w) { remarks.append(was) }
            if w.done { remarks.append("done") }
            if isNew(w.id), !erased.contains(w.id) {
                if w.subject.isEmpty { c.subject = w.part.isEmpty ? Store.whichSubject : "\(w.part), which subject?" }
                if w.due == nil, w.loose.isEmpty { c.due = Store.whichDay }
            }
        } else {
            // Until she has looked at it
            if justAdded.contains(w.id) { remarks.append("new") }
            // Without a column for the date the page still says what the band does not
            if k == .day { remarks += [late, w.due == nil ? w.loose : ""] }
        }
        c.remark = remarks.filter { !$0.isEmpty }.joined(separator: ", ").raised
        let note = Store.laid(w.note), beside = roomy && k != .list
        c.note = beside ? note : ""
        c.under = [[c.remark, roomy ? "" : w.time].filter { !$0.isEmpty }.joined(separator: ", "), beside ? "" : note].filter { !$0.isEmpty }.joined(separator: "\n")
        return c
    }
    // Long gaps in her notes were new lines in the sheet
    static func laid(_ note: String) -> String { Pattern.swap("[ \\t]{3,}", "\n", in: note.trimmingCharacters(in: .whitespacesAndNewlines)) }

    // The totals and the names of the columns, which stand above every table
    func opening(_ c: inout Compositor, _ k: Columns.Kind) {
        let t = totals, rows = CGFloat(max(t.types.count, t.priorities.count))
        var r = Row(id: page == .home ? .semester(semester) : .totals, form: .totals, name: page == .home ? Term.name(semester) : "To do"); r.y = c.y; r.kind = k
        r.height = t.whole == 0 ? Summary.bare : max(rows * Summary.row, Summary.ring) + Summary.around * 2; r.spoken = spoken(t); c.p.put(r); c.y += r.height
        var h = Row(id: .headings, form: .headings, name: "Columns"); h.kind = k; h.y = c.y; h.height = Columns.headings; h.base = 18; c.p.put(h); c.y += h.height
    }
    func spoken(_ t: Totals) -> String { t.whole == 0 ? t.finished == 0 ? "Nothing written down yet" : over(t.finished) : "\(t.whole) to do" }
    func over(_ n: Int) -> String { n == 1 ? "1 finished" : "All \(n) finished" }
    // One line of totals, for the pages that need their height
    func line(_ c: inout Compositor) { var r = Row(id: .totals, form: .line, name: "To do"); r.y = c.y; r.height = Columns.line + 4; r.base = 22; r.spoken = spoken(totals); c.p.put(r); c.y += r.height }
}

enum Summary { static let row: CGFloat = 18, ring: CGFloat = 96, around: CGFloat = 14, bare: CGFloat = 92 }

extension Compositor {
    // A band and the deadlines under it. What is written about them comes first.
    mutating func band(_ line: Row, _ works: [Work], _ k: Columns.Kind) {
        var r = line; r.form = .band; r.kind = k; r.y = y; r.base = 20
        r.stops = !r.rest.isEmpty || works.isEmpty && s.takesBlank(r.id)
        var at = Columns.high
        if s.blank == r.id { r.blankAt = at + 23; at += Columns.blank }
        if !r.says.isEmpty { r.saysAt = at + Grid.base; at += Columns.sentence }
        if !r.early.isEmpty { r.earlyAt = at + Grid.base; at += Columns.sentence }
        let cols = g.columns(k), roomy = g.width >= Columns.whole; var spots: [(UUID, Spot)] = []
        for w in works {
            let isOpen = s.open == w.id, cells = s.cells(w, on: r.id, k, roomy: roomy)
            var spot = Spot(form: isOpen ? .open : .full, on: r.id, x: cols.title.x, y: y + at, width: g.right - cols.title.x, words: cols.title.width, rows: Ruler.rows(w.heading, Grid.folded, cols.title.width, most: isOpen ? 4 : roomy ? 2 : 3), quiet: w.done, cells: cells)
            spot.kind = k; spot.lead = cols.title.x - g.left
            let title = spot.base + CGFloat(spot.rows - 1) * Grid.step, course = CGFloat(Ruler.rows(cells.subject, Grid.text, cols.course.width, most: 2) - 1) * Grid.note
            if isOpen { spot.height = title + Grid.step + ((tall?.id == w.id ? tall?.left : nil) ?? Compositor.guess(w, s, spot)) + 14 }
            else {
                spot.unders = cells.under.isEmpty ? 0 : Ruler.rows(cells.under, Grid.small, cols.title.width, most: 4)
                let note = cols.note.map { cells.note.isEmpty ? 0 : CGFloat(Ruler.rows(cells.note, Grid.small, $0.width, most: 3) - 1) * Grid.note } ?? 0
                let date = cols.date.map { CGFloat(Ruler.rows(cells.due, Grid.text, $0.width, most: 2) - 1) * Grid.note } ?? 0
                spot.height = max(title + (spot.unders > 0 ? CGFloat(spot.unders) * Grid.note + 2 : 0), spot.base + max(note, course, date)) + 11
            }
            spots.append((w.id, spot)); at += spot.height
        }
        r.height = at
        r.spoken = [r.spoken.isEmpty ? [r.name, r.detail].filter { !$0.isEmpty }.joined(separator: ", ") : r.spoken, works.isEmpty ? r.rest : s.count(works.count)].filter { !$0.isEmpty }.joined(separator: ". ")
        p.put(r); for (id, spot) in spots { p.put(id, spot) }
        y += r.height
    }
    // Close enough to start opening with; the view reports the real height
    static func guess(_ w: Work, _ s: Store, _ spot: Spot) -> CGFloat {
        let note = CGFloat(Ruler.rows(w.note.isEmpty ? Store.prompt : w.note, Grid.small, spot.width, most: 40)) * Grid.note, files = w.files.isEmpty ? 0 : CGFloat(w.files.count) * Grid.step + 2
        return note + files + Grid.row + Grid.note + 12
    }
}
