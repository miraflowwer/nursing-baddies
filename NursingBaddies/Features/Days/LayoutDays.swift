import Foundation

// The two short lists under Today, and the weeks between the days
enum Island {
    // Empty page around them and between them, how many deadlines each names, and the heights and baselines inside
    static let around: CGFloat = 40, between: CGFloat = 32, few = 5, row: CGFloat = 30, name: CGFloat = 26, first: CGFloat = 38, base: CGFloat = 20, week: CGFloat = 36
    // With less room than this a subject beside a name says nothing, and a rough date takes no more than this part of a row
    static let least: CGFloat = 60, side: CGFloat = 0.6
    static let hint = "Drag one onto a day, or click it"
}

extension Store {
    // While a list waits above them all days are folded, but any of them can be opened to look
    func days(_ c: inout Compositor, _ ghosts: [Work], listed: Bool = false) {
        let all = written, groups = Dictionary(grouping: ghosts + all) { home($0) }, fresh = c.fresh, early = all.filter(isEarly).sorted(by: Store.sooner)
        let dates = groups.keys.compactMap { p -> Date? in if case .day(let d) = p { d } else { nil } }.sorted()
        let opened: Place? = unfolded.flatMap { groups[$0] != nil || $0 == .today ? $0 : nil } ?? (listed ? nil : .today)
        // A line being typed is named first
        func sorted(_ p: Place) -> [Work] { let works = (groups[p] ?? []).sorted(by: Store.sooner); return p == opened ? works : works.filter { fresh.contains($0.id) } + works.filter { !fresh.contains($0.id) } }
        func put(_ p: Place) {
            let works = sorted(p); var r = line(p); r.taking = works.contains { fresh.contains($0.id) }; r.quiet = p == .done
            if p == opened { r.says = works.isEmpty ? statement : aside(p); return c.open(r, works) }
            if let one = works.first, fresh.contains(one.id) { r.subject = understood(one) }
            else {
                let names = Set(works.map(\.subject)).filter { !$0.isEmpty }
                r.subject = works.count == 1 ? works[0].course : names.count == 1 ? names.first! : names.isEmpty ? "" : "\(spelled(names.count).raised) subjects"
                r.due = works.count == 1 ? works[0].time : ""
            }
            if works.isEmpty { r.rest = statement }
            c.fold(r, works)
        }
        put(.today)
        // Unfolded, or folded under a list, what has no day is a line like any other
        let whole = listed || opened == .undated
        if listed, unfolded != .early { if !early.isEmpty { var r = line(.early); r.rest = count(early.count); c.fold(r, []) } }
        else { islands(&c, early, whole ? [] : sorted(.undated), opened) }
        if whole, groups[.undated] != nil { put(.undated) }
        var week: Date?
        for d in dates {
            let monday = islandWeek(of: d)
            if monday != week { week = monday; c.p.put(Row(id: .week(monday), form: .island, name: islandWeekName(monday), y: c.y, height: Island.week, base: Island.week - 11, x: c.g.left, width: c.g.right - c.g.left)); c.y += Island.week }
            put(.day(d))
        }
        if groups[.done] != nil { put(.done) }
    }
    // Side by side, both as high as the taller one. One alone takes the whole width.
    private func islands(_ c: inout Compositor, _ early: [Work], _ bare: [Work], _ opened: Place?) {
        if early.isEmpty && bare.isEmpty { return }
        let g = c.g, shownEarly = unfolded == .early ? early.count : min(early.count, Island.few), shownBare = min(bare.count, Island.few)
        // Below the names: how many more there are, and what can be done
        let rows = max(shownEarly + (early.count > shownEarly ? 1 : 0), bare.isEmpty ? 0 : shownBare + (bare.count > shownBare ? 1 : 0) + 1), high = Island.first + CGFloat(rows) * Island.row
        c.y += Island.around; let y = c.y
        func at(_ n: Int) -> CGFloat { Island.first + CGFloat(n) * Island.row }
        func row(_ p: Place, _ x: CGFloat, _ end: CGFloat, _ more: Int, _ n: Int) -> Row {
            var r = line(p); r.form = .island; r.y = y; r.height = high; r.base = Island.name; r.x = x; r.width = end - x
            // Here the count has a row of its own, so its place is a baseline
            if more > 0 { r.rest = "and \(spelled(more)) more"; r.restAt = at(n) + Island.base }
            r.spoken = "\(r.name), \(count(n + more))"; return r
        }
        if !early.isEmpty {
            let end = bare.isEmpty ? g.right : g.subject - Island.between, x = g.left + Grid.hang, wide = end - x
            c.p.put(row(.early, g.left, end, early.count - shownEarly, shownEarly)); let turn = c.p.rows.last!.turn
            if early.count > Island.few { c.p.stops.append(.line(.early)) }
            for (i, w) in early.prefix(shownEarly).enumerated() {
                let date = brief(w)
                c.p.copies[w.id] = Spot(form: .slim, on: .early, x: x, y: y + at(i), width: wide, height: Island.row, base: Island.base, words: wide - Ruler.width(date, Grid.small) - Grid.gap, cells: Cells(due: date), turn: turn)
                // Where its day is unfolded, or it stands in the other island, the arrow keys go to the deadline itself
                if home(w) != opened, !bare.prefix(shownBare).contains(where: { $0.id == w.id }) { c.p.stops.append(.work(w.id)) }
            }
        }
        if !bare.isEmpty {
            let left = early.isEmpty ? g.left : g.subject, x = left + Grid.hang, wide = g.right - x, more = bare.count - shownBare
            var r = row(.undated, left, g.right, more, shownBare), spots: [(UUID, Spot)] = []; r.taking = bare.contains { c.fresh.contains($0.id) }
            r.says = Island.hint; r.saysAt = at(shownBare + (more > 0 ? 1 : 0)) + Island.base
            for (i, w) in bare.prefix(shownBare).enumerated() {
                // The name comes first, then a rough date, and the subject only where there is room left for it
                let rough = [w.loose.raised, justAdded.contains(w.id) ? "New" : ""].filter { !$0.isEmpty }.joined(separator: ", "), side = rough.isEmpty ? 0 : min(Ruler.width(rough, Grid.small), wide * Island.side) + Grid.gap
                let name = Ruler.width(w.heading + ",", Grid.folded) + 2, subject = !w.course.isEmpty && wide - side - name >= Island.least ? w.course : ""
                r.under += [w.heading, subject, rough]
                spots.append((w.id, Spot(form: .slim, on: .undated, x: x, y: y + at(i), width: wide, height: Island.row, base: Island.base, words: subject.isEmpty ? wide - side : name, comma: !subject.isEmpty)))
            }
            // The others wait unseen behind the row that counts them, so they can travel when it unfolds
            for w in bare.dropFirst(shownBare).prefix(Compositor.behind) { spots.append((w.id, Spot(form: .folded, on: .undated, x: x, y: y + at(shownBare), width: wide, height: Island.row, base: Island.base, words: wide, shown: false))) }
            // Its name can be reached with the arrow keys, because unfolding it shows the others
            c.p.put(r); c.p.stops.append(.line(.undated)); for (id, spot) in spots { c.p.put(id, spot) }
        }
        c.y = y + high + Island.around
    }
    func line(_ p: Place) -> Row {
        switch p {
        case .day(let d): Row(id: p, number: d.says("d"), name: d.says("EEEE"), under: [d.says("MMMM")], spoken: d.says("EEEE, MMMM d"))
        case .early: Row(id: p, name: "Start early")
        case .undated: Row(id: p, name: "No day yet")
        case .done: Row(id: p, name: "Done today")
        default: Row(id: p, number: today.says("d"), name: "Today", under: [today.says("EEEE"), today.says("MMMM")], spoken: "Today, \(today.says("EEEE, MMMM d"))")
        }
    }
    // Late work that can go at once
    func aside(_ p: Place) -> String { p == .today && late.count >= Store.pile ? "\(spelled(late.count).raised) are past their date." : "" }

    // Weeks go from Monday to Sunday
    func islandWeek(of d: Date) -> Date { d.adding(-((cal.component(.weekday, from: d) + 5) % 7)) }
    func islandWeekName(_ monday: Date) -> String {
        let here = islandWeek(of: today), last = monday.adding(6); if monday == here { return "This week" }; if monday == here.adding(7) { return "Next week" }
        return "\(monday.says("MMMM d")) to \(last.says(monthStart(monday) == monthStart(last) ? "d" : "MMMM d"))" + (abs(days(monday)) < 200 ? "" : ", \(last.says("yyyy"))")
    }
}
