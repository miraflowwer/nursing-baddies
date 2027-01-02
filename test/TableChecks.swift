import Foundation

// The totals, the filter, the blank row and the pills
func checkTable() {
    // The word of a pill, its padding, its arrow and the gaps between them
    expect("the longest priority fits its pill", [Grid(width: 820, height: 600), Grid(width: 1200, height: 800)].allSatisfy { g in priorities.allSatisfy { Ruler.width($0, Grid.small) + 30 <= g.columns(.subject).weight.width } })
    let sizes = [wide, least, full]
    func made(_ title: String, _ due: Int? = 3, _ change: (inout Work) -> Void = { _ in }) -> Work { var w = Work(title: title, subject: "Ethics"); w.term = 12; w.due = due.map { t.adding($0) }; w.type = "Test"; change(&w); return w }
    func store(_ items: [Work], _ page: Page = .home) -> Store { let s = Store(today: t); s.items = items; s.show(page); return s }
    let high = Sieve(fact: .priority, name: "High"), ethics = Place.subject("Ethics", 12), sixth = Place.day(t.adding(6))

    // The totals
    let mixed = store([made("A"), made("B") { $0.type = ""; $0.priority = "Low" }, made("C") { $0.priority = "High"; $0.status = "In Progress" }, made("D") { $0.status = "On Hold"; $0.type = "Exam" }, made("E") { $0.status = "Passed" }, made("F") { $0.term = 11; $0.subject = "MMW" }]), n = mixed.totals
    expect("each group of totals adds up to the whole", n.whole == 4 && n.finished == 1 && [n.types, n.priorities, n.statuses].allSatisfy { $0.reduce(0) { $0 + $1.n } == 4 })
    expect("in the order of her sheet, no type last", n.types.map(\.sieve.title) == ["Test", "Exam", "No type"] && n.priorities.map(\.sieve.name) == ["High", "Medium", "Low"] && n.statuses.map(\.sieve.name) == ["In Progress", "Not Started", "On Hold"])
    mixed.show(.days); expect("Days counts every semester", mixed.totals.whole == 5)
    says("where it piles up", mixed.totals.says, "Five are due Sunday."); says("one late", store([made("L", -1), made("M")]).totals.says, "One is past its date."); says("nothing at all", store([]).spoken(store([]).totals), "Nothing written down yet"); says("everything done", store([made("E") { $0.status = "Passed" }]).spoken(store([made("E") { $0.status = "Passed" }]).totals), "1 finished")

    // The filter
    let s = store(real.items), whole = sheet(s), few = s.items.count { !$0.done && $0.term == 12 && $0.priority == "High" }
    s.sift(high); let only = sheet(s); expect("a filter leaves only what it names", few > 0 && only.order.count == few && only.order.allSatisfy { s.work($0)!.priority == "High" } && bands(only).allSatisfy { !named(only, $0.id).isEmpty } && stacked(only) && inside(only)); expect("the totals stay", s.totals.whole == 14)
    let one = s.work(only.order[0])!; s.tick(one); expect("what she ticks keeps its place for a moment", sheet(s).lines == only.lines); s.settling = [:]; expect("and then goes", sheet(s).order.count == few - 1); s.undo(); expect("until it is undone", sheet(s) == only)
    s.draft = "Ethics quiz Jan 20"; expect("a typed deadline is seen through the filter", sheet(s).lines[s.ghost]?.on == ethics); s.clear()
    let waits = made("Paper"); s.batch = [waits]; expect("the waiting list too", sheet(s).lines[waits.id]?.on == .new); s.batch = []
    s.back(); expect("Escape takes the filter off", s.sieve == nil && sheet(s) == whole); s.sift(high); s.sift(high); expect("so does the same bar", sheet(s) == whole)
    let last = store([made("Only") { $0.priority = "High" }, made("Other")]); last.sift(high); last.edit(last.items[0].id) { $0.priority = "Low" }; last.settling = [:]; expect("a filter that matches nothing rests", last.sifting == nil && sheet(last).order.count == 2)
    for page in [Page.week, .month, .days] { s.show(page); s.sieve = high; let p = sheet(s); expect("the filter holds on \(page.rawValue)", p.lines.keys.allSatisfy { s.work($0)!.priority == "High" } && stacked(p)); s.sieve = nil }

    // Finished work
    let fin = store([made("Open"), made("Old") { $0.status = "Passed"; $0.doneOn = t.adding(-3) }]); says("finished work is counted in its band", sheet(fin).row(ethics)?.rest, "1 finished"); fin.unfold(ethics); expect("and opens under the rest", named(sheet(fin), ethics) == fin.items.map(\.id)); fin.unfold(ethics); expect("and folds", named(sheet(fin), ethics).count == 1)

    // The blank row
    let b = store([made("A")]); b.begin(blank: ethics); let open = sheet(b); expect("Add opens one row above the others", open.row(ethics)!.blankAt > Columns.high && open.lines[b.items[0].id]!.y > open.row(ethics)!.y + open.row(ethics)!.blankAt && inside(open) && stacked(open))
    expect("what is written there belongs to the subject", b.keep("quiz Jan 20 high", on: ethics) == nil && b.items.count == 2 && b.items[1].subject == "Ethics" && b.items[1].due == day(2027, 1, 20) && b.items[1].priority == "High" && b.items[1].type == "Test"); b.undo(); expect("in one step", b.items.count == 1)
    _ = b.keep("Funda notes", on: ethics); expect("the band counts more than another subject in the words", b.items.last!.subject == "Ethics" && b.items.last!.title == "Funda notes"); expect("nothing written adds nothing", b.keep("  ", on: ethics) == nil && b.items.count == 2)
    b.begin(blank: ethics); b.back(); expect("Escape closes it", b.blank == nil && b.page == .home); b.show(.days); _ = b.keep("Lab gown", on: sixth); expect("under a day it is due that day", b.items.last!.due == t.adding(6)); _ = b.keep("Lab gown Jan 12", on: sixth); expect("unless she says another", b.items.last!.due == day(2027, 1, 12))
    expect("the list and the done take no row", [.new, .done, .span].allSatisfy { !b.takesBlank($0) })

    // Every row, in every window, with the longest words she could have
    let long = (0..<60).map { i in made(i % 4 == 0 ? "A name so long that it has to take a second line somewhere on this sheet, whatever the size of the window is" : "Quiz \(i)", i % 9 == 0 ? nil : i - 4) { $0.note = i % 3 == 0 ? String(repeating: "Bring soap and gloves. ", count: 6) : ""; $0.subject = i % 2 == 0 ? "Fundamentals of Nursing" : "Ethics"; $0.part = "RLE"; $0.status = ["Not Started", "In Progress", "On Hold", "Passed"][i % 4]; if $0.due == nil { $0.loose = "around the end of January 2027" } } }
    for page in [Page.home, .days] { for g in sizes { let s = store(long, page), p = sheet(s, g); expect("sixty rows on \(page.rawValue) at \(Int(g.width))", stacked(p) && inside(p) && apart(p) && p.order.count == Set(p.order).count) } }
    for (n, k) in [(types, 0), (priorities, 1), (statuses, 2)] { for g in sizes { let c = g.columns(.subject), w = [c.kind, c.weight, c.state][k].width; expect("every word fits its pill at \(Int(g.width))", n.allSatisfy { Ruler.width($0, Grid.small) + 26 <= w }) } }

    // Words on their pills, on the bands and on the page
    func light(_ c: Int) -> Double { [(16, 0.2126), (8, 0.7152), (0, 0.0722)].reduce(0) { let v = Double(c >> $1.0 & 255) / 255; return $0 + $1.1 * (v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)) } }
    func contrast(_ a: Int, _ b: Int) -> Double { let x = light(a), y = light(b); return (max(x, y) + 0.05) / (min(x, y) + 0.05) }
    for c in Tint.allCases { let f = c.fill, x = c.text, s = x.strong!; expect("the words of \(c) can be read", contrast(x.light, f.light) >= 4.5 && contrast(x.dark, f.dark) >= 4.5 && contrast(s.light, f.light) >= 7 && contrast(s.dark, f.dark) >= 7) }
}
