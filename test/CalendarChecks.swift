import Foundation

func checkCalendar() {
    func made(_ title: String, _ due: Date?, _ subject: String = "Ethics") -> Work { var w = Work(title: title, subject: subject); w.due = due; return w }
    func store(_ p: Page, _ on: Date?, _ items: [Work]) -> Store { let s = Store(today: t); s.items = items; s.page = p; s.shownDay = on; return s }
    // Slots neither missing nor on top of each other, nothing listed twice, and nothing outside its week
    func sound(_ name: String, _ s: Store, _ g: Grid, weeks: Int) {
        let p = sheet(s, g), days = p.slots.map(\.day), rows = p.rows.filter { if case .week = $0.id { true } else { false } }
        expect("\(name): \(weeks) weeks", rows.count == weeks && days.count == weeks * 7 && Set(days).count == days.count && days == days.sorted())
        expect("\(name): days do not overlap", !p.slots.indices.contains { i in p.slots.indices.contains { $0 > i && p.slots[i].frame.insetBy(dx: 0.01, dy: 0.01).intersects(p.slots[$0].frame.insetBy(dx: 0.01, dy: 0.01)) } })
        expect("\(name): rows follow each other", zip(p.rows, p.rows.dropFirst()).allSatisfy { $0.y + $0.height <= $1.y + 0.01 })
        expect("\(name): each deadline at most once", Set(p.order).count == p.order.count && p.lines.count == p.order.count)
        expect("\(name): each stop once", Set(p.stops).count == p.stops.count)
        expect("\(name): titles stand in their day", p.lines.allSatisfy { _, l in l.form != .cell || p.slots.contains { .day($0.day) == l.on && $0.frame.insetBy(dx: -0.01, dy: -0.01).contains(CGRect(x: l.x, y: l.y, width: l.width, height: l.height)) } })
        expect("\(name): days take a deadline", p.slots.allSatisfy { p.place(at: CGPoint(x: $0.frame.midX, y: $0.frame.midY)) == .day($0.day) })
    }
    let many = (0..<40).map { made("Deadline number \($0) with a long name", day(2027, 1, 1 + $0 * 7 % 31)) } + [made("Someday", nil)]
    for (n, g) in [("smallest", least), ("usual", wide), ("full", full)] {
        for page in [Page.month, .week] {
            sound("\(page) January 2027, \(n)", store(page, day(2027, 1, 12), many), g, weeks: 6); sound("\(page) February 2027, \(n)", store(page, day(2027, 2, 10), many), g, weeks: 5)
            sound("\(page) May 2027, \(n)", store(page, day(2027, 5, 10), many), g, weeks: 6); sound("\(page) New Year, \(n)", store(page, nil, many), g, weeks: 5)
            let s = store(page, day(2027, 1, 12), many); s.unfolded = .day(day(2027, 1, 13)); sound("\(page) with an open day, \(n)", s, g, weeks: 6)
        }
    }

    // A crowded day
    let d = day(2027, 1, 4), crowd = (0..<6).map { made("Work \($0)", d) }, s = store(.month, d, crowd); var p = sheet(s), w = p.row(.week(day(2027, 1, 3)))!
    expect("two titles and how many more", p.lines.count == 2 && w.more[1] == "and four more"); expect("a week without work is 40 high", p.row(.week(day(2027, 1, 10)))!.height == 40)
    s.items = Array(crowd.prefix(3)); p = sheet(s); expect("three titles fit", p.lines.count == 3 && p.row(.week(day(2027, 1, 3)))!.more.allSatisfy(\.isEmpty))
    s.items = crowd; s.choose(d); p = sheet(s); w = p.row(.week(day(2027, 1, 3)))!
    expect("a day opens right under its week", p.row(.day(d))!.y == w.y + w.height && p.row(.day(d))!.form == .band && p.lines.count == 6 && p.lines.values.allSatisfy { $0.form == .full } && w.under[1].split(separator: " ").count == 2)
    s.choose(d); expect("and folds again", s.unfolded == nil)
    s.choose(day(2027, 1, 6)); p = sheet(s); expect("an empty day opens too", p.row(.day(day(2027, 1, 6)))?.says == "Nothing is due"); s.unfolded = nil
    s.unfolded = .day(day(2027, 3, 9)); expect("a day opened from elsewhere is in sight", sheet(s).row(.day(day(2027, 3, 9))) != nil && sheet(s).row(.span)?.name == "March 2027"); s.unfolded = nil

    // Turning there and back
    for page in [Page.month, .week] { for on in [nil, day(2027, 1, 31), day(2027, 2, 28)] as [Date?] {
        let s = store(page, on, many), was = sheet(s); s.turnSpan(true); let there = sheet(s); s.turnSpan(false); let back = sheet(s)
        expect("\(page) turns there and back from \(on?.says(Work.stamp) ?? "today")", there.slots != was.slots || there.lines != was.lines || there.rows != was.rows); expect("\(page) is back at \(on?.says(Work.stamp) ?? "today")", back == was)
    } }
    let turn = store(.month, nil, []); turn.turnSpan(true); says("the month after December", sheet(turn).row(.span)?.name, "January 2027"); says("its neighbours", sheet(turn).row(.span)?.under.joined(separator: " "), "December February")
    let over = store(.week, nil, [made("Hand in", day(2027, 1, 2))]); p = sheet(over); let big = p.rows.filter { !$0.quiet && $0.id != .span && $0.id != .totals }
    expect("the week over New Year holds both years", big.map(\.id) == [.week(day(2026, 12, 27))] && p.lines.values.first?.on == .day(day(2027, 1, 2)) && big[0].height > 160 && p.rows.filter(\.quiet).allSatisfy { $0.height == 28 })
    over.choose(day(2026, 12, 8)); expect("a click opens another week", over.unfolded == nil && sheet(over).row(.week(day(2026, 12, 6)))?.quiet == false)
    let edge = store(.week, day(2027, 1, 12), []); edge.choose(day(2026, 12, 28)); says("its first week keeps the month", sheet(edge).row(.span)?.name, "January 2027")

    // Words
    let words = store(.month, nil, [made("quiz", d, "Micropara"), made("Handwashing", d.adding(8)), made("Handwashing demonstration sheet", day(2026, 12, 29))])
    says("a plain title gets its subject", words.brief(words.items[0], 200), "Quiz, Micropara"); says("a full one does not", words.brief(words.items[1], 200), "Handwashing")
    says("a late one says so", words.brief(words.items[2], 400), "Handwashing demonstration sheet, late"); expect("also when it is cut", words.brief(words.items[2], 90).hasSuffix("\u{2026} late") && Ruler.width(words.brief(words.items[2], 90), Grid.small) <= 90)
    let read = store(.month, nil, [made("quiz", day(2027, 1, 12)), made("essay", day(2027, 1, 12))]); says("how a day is read", read.spokenDay(day(2027, 1, 12)), "Tuesday, January 12, two deadlines: Quiz, Essay"); says("one deadline", words.spokenDay(d), "Monday, January 4, one deadline: Quiz")
    // A line being typed is seen, also when its day is not
    for line in ["Ethics quiz Jan 5", "Ethics quiz Mar 5", "Ethics quiz"] { let s = store(.month, day(2027, 1, 1), many); s.draft = line; let g = s.typed(line).ghosts, p = s.plan(wide, s.typed(line)); expect("typed on the month: \(line)", !g.isEmpty && g.allSatisfy { p.lines[$0.id] != nil }) }

    // On the Week page the week of a typed date opens, and goes back when the line is gone
    for (line, on, name) in [("Ethics quiz Jan 20", day(2027, 1, 20), "January 2027"), ("Ethics quiz Mar 9", day(2027, 3, 9), "March 2027"), ("Ethics quiz Feb 3", day(2027, 2, 3), "January 2027")] {
        let s = store(.week, day(2027, 1, 5), many), was = sheet(s); s.draft = line; let p = sheet(s), g = s.typed(line).ghosts
        expect("typed on the week: \(line)", g.count == 1 && p.lines[g[0].id]?.on == .day(on) && p.lines[g[0].id]?.form == .cell && p.row(.week(Weeks.start(on)))?.quiet == false); says("the month over \(line)", p.row(.span)?.name, name)
        s.draft = ""; expect("and the week is back after \(line)", sheet(s) == was)
    }
    let two = store(.week, day(2027, 1, 5), []), a = made("One", day(2027, 1, 20)), b = made("Two", day(2027, 1, 28)), both = two.plan(wide, Typed(ghosts: [a, b]))
    expect("of two typed dates both are seen", both.lines[a.id]?.form == .cell && both.lines[b.id]?.form == .folded)
    // What waits on the list
    let wait = store(.days, nil, [a]); wait.batch = [a, b]; wait.erased = [a.id]
    says("one to be deleted is kept", wait.leaving(a), "Keep it"); says("a new one is left out", wait.leaving(b), "Leave it out"); wait.leaveOut(a); expect("keeping it leaves the planner alone", wait.items.contains(a) && !wait.isNew(a.id))
    let source = (try? String(contentsOfFile: "NursingBaddies/Features/Days/Line.swift", encoding: .utf8)) ?? ""; expect("a waiting deadline is never ticked from its line", source.contains("waits ? store.leaveOut(w) : store.tick(w)") && source.contains("if waits, !isOpen { Button(store.leaving(w)) { store.leaveOut(w) }"))
    // Nothing is cut that has room for a second row
    let room = Weeks.room(wide), long = store(.week, d, [made("Quiz", d, "Health Assessment RLE")]).piece(made("Quiz", d, "Health Assessment RLE"), room, large: true)
    expect("a long subject takes two rows", long.under.first?.rows == 2 && long.height == 16 + 2 * Grid.note + 12)
    let packed = store(.week, d, (0..<12).map { made("Work \($0)", d) }); let q = sheet(packed), r = q.row(.week(day(2027, 1, 3)))!; expect("how many more follows the last title inside its week", !r.more[1].isEmpty && q.end(of: .day(d))! + 14 < r.y + r.height)
}
