import SwiftUI

// Weeks as ruled lines with seven places. A month stacks them, and on the Week page one of them takes the height.
struct Weeks {
    // A week without work, one that is only a line, the baseline of the numbers, and how many titles a day of the month names
    static let bare: CGFloat = 40, slim: CGFloat = 28, number: CGFloat = 27, most = 3
    // Where titles begin, from row to row in a month, and room at the end of a column so two days never touch
    static let head: CGFloat = 35, row: CGFloat = 19, gutter: CGFloat = 18, least: CGFloat = 160, more: CGFloat = 26
    static func column(_ g: Grid) -> CGFloat { (g.right - g.left) / 7 }
    static func room(_ g: Grid) -> CGFloat { (column(g) - gutter).rounded(.down) }
    static func start(_ d: Date) -> Date { d.adding(1 - cal.component(.weekday, from: d)) }
    static func days(_ first: Date) -> [Date] { (0..<7).map { first.adding($0) } }
    // The first days of the four to six weeks that hold a day of this month
    static func of(_ d: Date) -> [Date] { let next = cal.date(byAdding: .month, value: 1, to: monthStart(d))!, all = monthDays(d); return stride(from: 0, to: 42, by: 7).map { all[$0] }.filter { $0 < next } }
}
// One title in a day: its rows, the soft words under it and its height
struct DayTitle: Equatable { struct Under: Equatable { let text: String, rows: Int, on: CGFloat }; let rows: Int, under: [Under], base: CGFloat, height: CGFloat }

extension Spot {
    // On the Week page the title in a day is larger, and there its place is always higher than a row of the month
    var large: Bool { form == .cell && height > Weeks.row }
    var type: CGFloat { large ? Grid.folded : size }
    var leading: CGFloat { form == .cell ? Grid.step : Grid.leading }
}

extension Plan {
    // Where the last title in a day ends, so "and four more" follows it
    func end(of p: Place) -> CGFloat? { lines.values.filter { $0.form == .cell && $0.on == p }.map { $0.y + $0.height }.max() }
}

extension Store {
    // The day whose week or month is on show. What was opened from elsewhere, as by a search, is always in sight.
    var showing: Date {
        let d = shownDay ?? today
        switch unfolded {
        case .day(let x) where !(page == .week ? [Weeks.start(d)] : Weeks.of(d)).contains(Weeks.start(x)): return x
        case .week(let f) where page == .week && f != Weeks.start(d): return within(f, d)
        default: return d
        }
    }
    // A week can begin in the month before. Choosing it keeps the month on show.
    private func within(_ x: Date, _ d: Date) -> Date { monthStart(x) == monthStart(d) ? x : max(Weeks.start(x), monthStart(d)) }

    func turnSpan(_ on: Bool) {
        guard page == .week || page == .month else { return }
        flip(to: page == .week ? showing.adding(on ? 7 : -7) : cal.date(byAdding: .month, value: on ? 1 : -1, to: monthStart(showing))!)
    }
    // Shows the week or month of a day. The one of today is shown as today, so it goes along at midnight.
    func flip(to d: Date) {
        let same = page == .week ? Weeks.start(d) == Weeks.start(today) && monthStart(d) == monthStart(today) : monthStart(d) == monthStart(today)
        settling = [:]; withAnimation(Motion.step) { shownDay = same ? nil : d; unfolded = nil; open = nil; cursor = nil }
    }
    // A click on a day: it opens under its week, or its week opens first
    func choose(_ d: Date, slim: Bool? = nil) { slim ?? (page == .week && Weeks.start(d) != Weeks.start(showing)) ? flip(to: within(d, showing)) : unfold(.day(d)) }

    func isLate(_ w: Work) -> Bool { !w.done && w.due.map { days($0) < 0 } ?? false }
    // The title in a day of the month. "Quiz" alone says little, so it gets its subject, and "late" is never cut off.
    func brief(_ w: Work, _ room: CGFloat) -> String {
        let bare = w.title.lowercased().split(whereSeparator: \.isWhitespace).allSatisfy { Pattern.find("^(?:\(Sorter.Kind.strong)|long|short|pop|lab|rle|lec|lecture)$", in: String($0)) != nil }
        let whole = bare && !w.subject.isEmpty ? "\(w.heading), \(w.subject)" : w.heading; guard isLate(w) else { return whole }
        if Ruler.width(whole + ", late", Grid.small) <= room { return whole + ", late" }
        var cut = whole; while !cut.isEmpty, Ruler.width(cut + "\u{2026} late", Grid.small) > room { cut.removeLast() }
        return cut.trimmingCharacters(in: .whitespaces) + "\u{2026} late"
    }
    func piece(_ w: Work, _ room: CGFloat, large: Bool) -> DayTitle {
        guard large else { return DayTitle(rows: 1, under: [], base: 14, height: Weeks.row) }
        let rows = Ruler.rows(w.heading, Grid.folded, room, most: 3), words = [w.course, [w.time, isLate(w) ? "late" : ""].filter { !$0.isEmpty }.joined(separator: ", ")].filter { !$0.isEmpty }
        // A long subject takes a second row, so "RLE" at its end can be read
        var under: [DayTitle.Under] = [], on = CGFloat.zero; for s in words { let n = Ruler.rows(s, Grid.small, room, most: 2); under.append(.init(text: s, rows: n, on: on + Grid.note)); on += CGFloat(n) * Grid.note }
        return DayTitle(rows: rows, under: under, base: 16, height: 16 + CGFloat(rows - 1) * Grid.step + on + 12)
    }
    // What taking a waiting deadline off the list means: one marked to be deleted stays in the planner
    func leaving(_ w: Work) -> String { isNew(w.id) && erased.contains(w.id) ? "Keep it" : "Leave it out" }
    // How VoiceOver reads a day
    func spokenDay(_ d: Date) -> String {
        let works = written.filter { $0.due == d }.sorted(by: Store.sooner), day = d.says("EEEE, MMMM d")
        return works.isEmpty ? "\(day), nothing due" : "\(day), \(spelled(works.count)) \(works.count == 1 ? "deadline" : "deadlines"): \(works.map { $0.heading + (isLate($0) ? ", late" : "") }.joined(separator: ", "))"
    }

    func week(_ c: inout Compositor, _ ghosts: [Work]) {
        // The week of a typed date opens while she types
        let typed = ghosts.lazy.compactMap(\.due).first, d = typed.map { Weeks.of(showing).contains(Weeks.start($0)) ? within($0, showing) : $0 } ?? showing, big = Weeks.start(d), weeks = Weeks.of(d), last = big.adding(-7), next = big.adding(7)
        func span(_ f: Date) -> String { let e = f.adding(6); return "\(f.says("MMM d")) to \(e.says(monthStart(e) == monthStart(f) ? "d" : "MMM d"))" }
        let groups = top(&c, ghosts, d, big..<next, [span(last), span(next)])
        let left = c.g.height - Grid.foot - c.y - CGFloat(weeks.count - 1) * Weeks.slim
        for f in weeks { if f == big { full(&c, f, groups, month: monthStart(d), height: max(left, Weeks.least)) } else { slim(&c, f) } }
    }
    func month(_ c: inout Compositor, _ ghosts: [Work]) {
        let first = monthStart(showing), weeks = Weeks.of(first)
        let groups = top(&c, ghosts, first, weeks[0]..<weeks.last!.adding(7), [-1, 1].map { cal.date(byAdding: .month, value: $0, to: first)!.says("MMMM") })
        for f in weeks { full(&c, f, groups, month: first, height: nil) }
    }

    // The name of the month, what has no day or is being typed for one out of sight, and the names of the days
    private func top(_ c: inout Compositor, _ ghosts: [Work], _ month: Date, _ seen: Range<Date>, _ beside: [String]) -> [Date?: [Work]] {
        let fresh = c.fresh, groups = Dictionary(grouping: ghosts + written) { $0.due }.mapValues { $0.sorted { a, b in fresh.contains(a.id) != fresh.contains(b.id) ? fresh.contains(a.id) : Store.sooner(a, b) } }
        var r = Row(id: .span, form: .week, name: month.says("MMMM yyyy"), under: beside); r.y = c.y; r.height = 44; r.base = 30; r.spoken = r.name
        c.p.put(r); let at = c.p.rows.count - 1; c.y += r.height
        if let works = groups[nil] { side(&c, line(.undated), works) }
        for (d, works) in Dictionary(grouping: ghosts.filter { $0.due.map { !seen.contains($0) } ?? false }, by: { $0.due! }).sorted(by: { $0.key < $1.key }) { side(&c, line(.day(d)), works) }
        c.p.rows[at].restAt = c.y - r.y + 17; c.y += 26
        return groups
    }
    private func side(_ c: inout Compositor, _ line: Row, _ works: [Work]) {
        var r = line; r.taking = works.contains { c.fresh.contains($0.id) }; if unfolded == r.id { return c.open(r, works) }
        if r.taking { r.subject = understood(works[0]) } else if works.count == 1 { r.subject = works[0].course; r.due = works[0].time }
        c.fold(r, works)
    }

    // A week that is only a line of numbers
    private func slim(_ c: inout Compositor, _ first: Date) {
        var r = Row(id: .week(first), form: .week, name: "Week of \(first.says("MMMM d"))", quiet: true); r.y = c.y; r.height = Weeks.slim; r.base = 19
        c.p.put(r); c.p.stops.append(.line(r.id)); slots(&c, first, r); c.y += r.height
    }
    private func slots(_ c: inout Compositor, _ first: Date, _ r: Row) {
        let wide = Weeks.column(c.g); for (i, d) in Weeks.days(first).enumerated() { c.p.slots.append(Slot(day: d, frame: CGRect(x: c.g.left + CGFloat(i) * wide, y: r.y, width: wide, height: r.height))) }
    }
    // A week with its titles, and under it the day that is open. With a height it is the week of the Week page.
    private func full(_ c: inout Compositor, _ first: Date, _ groups: [Date?: [Work]], month: Date, height: CGFloat?) {
        let large = height != nil, room = Weeks.room(c.g), days = Weeks.days(first), opened = days.first { unfolded == .day($0) }
        var named: [[(Work, DayTitle)]] = [], r = Row(id: .week(first), form: .week, name: "Week of \(first.says("MMMM d"))"), tall = Weeks.bare
        for d in days {
            let all = (groups[d] ?? []).map { ($0, piece($0, room, large: large)) }; var n = all.count
            if let height {
                func sum(_ n: Int) -> CGFloat { all.prefix(n).reduce(Weeks.head) { $0 + $1.1.height } + (n < all.count ? Weeks.more : 0) }
                while n > 1, sum(n) > height { n -= 1 }; tall = max(tall, sum(n))
            } else {
                if n > Weeks.most { n = Weeks.most - 1 }; if n > 0 { tall = max(tall, Weeks.head + CGFloat(min(all.count, Weeks.most)) * Weeks.row + 10) }
            }
            named.append(Array(all.prefix(n))); r.more.append(n < all.count ? "and \(spelled(all.count - n)) more" : "")
            // The titles of the open day stand below, so here they are only words
            r.under.append(d == opened ? all.prefix(n).map(\.0.id.uuidString).joined(separator: " ") : "")
            if all.contains(where: { c.fresh.contains($0.0.id) }) { r.due = d.says(Work.stamp) }
        }
        // While a day is open the week takes only what it needs, so the open day is in sight
        r.y = c.y; r.base = Weeks.number; r.height = large && opened == nil ? max(tall, height!) : tall
        c.p.put(r); slots(&c, first, r)
        for (i, d) in days.enumerated() where d != opened {
            c.p.stops.append(.line(.day(d))); var y = r.y + Weeks.head; let x = c.g.left + CGFloat(i) * Weeks.column(c.g)
            for (w, k) in named[i] {
                c.p.put(w.id, Spot(form: .cell, on: .day(d), x: x, y: y, width: room, height: k.height, base: k.base, words: room, rows: k.rows, quiet: w.done || !c.fresh.contains(w.id) && monthStart(d) != month)); y += k.height
            }
        }
        c.y += r.height
        if let d = opened { let works = groups[d] ?? []; var o = line(.day(d)); o.taking = works.contains { c.fresh.contains($0.id) }; if works.isEmpty { o.says = "Nothing is due" }; c.open(o, works) }
    }
}
