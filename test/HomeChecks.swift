import Foundation

func checkHome() {
    let s = Store(today: t); s.items = real.items; s.show(.home); let first = sheet(s)
    func semesters(_ p: Plan) -> [Int] { p.rows.compactMap { if case .semester(let id) = $0.id { id } else { nil } } }
    func subjects(_ p: Plan, _ term: Int) -> Int { p.rows.filter { if case .subject(_, term) = $0.id { true } else { false } }.count }
    let row = first.row(.years)
    expect("the four years stand first, in one row", first.rows.first?.id == .years && row?.form == .years && row?.name == "1st Year" && row?.under == ["1st Year", "2nd Year", "3rd Year", "4th Year"])
    expect("the first year shows its two semesters and nothing of another year", semesters(first) == [12, 11] && !first.rows.contains { if case .next = $0.id { true } else { false } } && first.rows.last?.id == .semester(11))
    expect("open work of the shown semester has its place", first.order.count == 14 && first.row(.semester(12))?.name == "2nd Semester" && first.row(.semester(12))?.says == "14 to do" && first.row(.semester(11))?.rest == "All 30 finished" && first.row(.subject("Ethics", 12))!.quiet && first.row(.subject("Pathfit", 12))!.due == "Wed, Jan 6")
    s.unfold(.semester(11)); let past = sheet(s)
    expect("an old semester unfolds in its place", semesters(past) == [12, 11] && past.row(.semester(11))?.form == .head && past.row(.semester(12))?.rest == "14 to do" && subjects(past, 11) == 8 && subjects(past, 12) == 0 && stacked(past)); s.back(); expect("and folds again", sheet(s) == first)

    // Turning the years
    s.turnYear(false); expect("there is no year before the first", sheet(s) == first)
    s.turnYear(true); let second = sheet(s)
    expect("a year without anything says so and can be started", second.rows.map(\.id) == [.years, .next(21)] && second.row(.years)?.name == "2nd Year" && second.row(.next(21))?.name == "Start 1st Semester" && second.row(.next(21))?.rest == "Not started" && second.stops == [.line(.next(21))])
    for _ in 0..<5 { s.turnYear(true) }; expect("nor one after the fourth", s.shownYear == 4 && sheet(s).rows.last?.id == .next(41)); s.showYear(1); expect("a year can be chosen", sheet(s) == first)
    s.unfold(.next(21)); let starting = sheet(s); expect("starting one from the menu shows its year", s.shownYear == 2 && starting.row(.next(21))?.form == .open && starting.row(.next(21))?.name == "1st Semester" && stacked(starting))
    expect("the second year is started", s.begin(21, ["Pharmacology"]) == nil && s.shownYear == 2 && s.semester == 21); let begun = sheet(s)
    expect("and offers only its own next semester", semesters(begun) == [21] && subjects(begun, 21) == 1 && begun.rows.last?.id == .next(22) && begun.rows.last?.rest == "")
    s.turnYear(false); let before = sheet(s); expect("the first year is still there", s.semester == 12 && semesters(before) == [12, 11] && before.order.count == 14 && before.rows.last?.id == .semester(11)); s.turnYear(true); expect("and the second can be visited again", sheet(s) == begun)
    let funda = s.items.first { !$0.done && $0.term == 12 }!; s.approach(funda.id); expect("going to a deadline shows its year", s.shownYear == 1 && sheet(s).lines[funda.id]?.form == .open)
    s.show(.days); expect("unfinished work of an earlier semester keeps its place in Days", s.opened.count == 14 && sheet(s).lines[funda.id]!.on == s.home(funda) && sheet(s).order == sheet(real).order)
    s.show(.home); s.showYear(2); s.undo(); expect("starting it is undone", s.terms.map(\.id) == [11, 12] && sheet(s).rows.map(\.id) == second.rows.map(\.id)); s.showYear(1); expect("and nothing else has changed", sheet(s) == first)
    let far = Store(today: t); _ = far.begin(51, []); far.show(.home); expect("a fifth year gets a place once she is in it", sheet(far).row(.years)?.under.count == 5 && sheet(far).row(.years)?.name == "5th Year")

    // What waits on the new list
    var paper = Work(title: "reflection paper", subject: "Ethics"); paper.term = 12; paper.due = t.adding(9); s.batch = [paper]
    for g in [wide, least, full] {
        let p = sheet(s, g), ethics = p.row(.subject("Ethics", 12))!
        says("a waiting paper is named in its line at \(Int(g.width))", ethics.rest + ethics.subject, "Reflection paper, not added yet"); expect("and is put down once at \(Int(g.width))", p.lines[paper.id]?.on == .new && !ethics.quiet && Set(p.order).count == p.order.count && stacked(p) && inside(p) && apart(p))
    }
    var talkOf = paper; talkOf.id = UUID(); talkOf.subject = funda.subject; talkOf.title = "a report with a name far too long for the column beside the titles of its subject"; s.batch = [paper, talkOf]
    says("a long name gives way to a number", sheet(s, least).row(.subject(funda.subject, 12))!.subject, "One not added yet"); expect("and the titles make room", apart(sheet(s, least)) && sheet(s, least).lines.values.filter { $0.on == .subject(funda.subject, 12) && $0.shown }.allSatisfy { $0.x + $0.width <= least.subject - Grid.gap + 3 })
    s.unfold(.subject("Ethics", 12)); says("an unfolded subject says it too", sheet(s).row(.subject("Ethics", 12))!.says, "Reflection paper, not added yet"); s.unfold(.subject("Ethics", 12))
    var moved = funda; moved.due = t.adding(20); s.batch = [moved]; expect("a change is not something to add", !sheet(s).rows.contains { ($0.rest + $0.subject).contains("not added") } && sheet(s).row(.semester(12))?.says == "14 to do")
    s.batch = []; expect("without a list the page is as before", sheet(s) == first)

    // Waiting work keeps a place on Home, whatever happens to its subject or semester meanwhile
    func waits(_ subject: String, _ term: Int = 12) -> Work { var w = Work(title: "Paper", subject: subject); w.term = term; w.due = t.adding(14); return w }
    func fresh(_ items: [Work] = []) -> Store { let s = Store(today: t); s.items = items; s.show(.home); return s }
    func stands(_ s: Store, _ w: Work) -> Bool { s.show(.home); s.approach(w.id); let p = sheet(s), on = s.work(w.id).map { Place.subject($0.subject, $0.term) }; return p.lines[w.id]?.form == .open && p.lines[w.id]?.on == on && stacked(p) && inside(p) }
    do { let s = fresh(), w = waits("Ethics"); s.batch = [w]; s.removeSubject("Ethics", from: 12); expect("a subject something waits for stays", s.count(of: "Ethics", in: 12) == 1 && s.terms == Term.standard); s.addAll(); expect("and takes it", stands(s, w)) }
    do {
        let old = waits("Ethics"), s = fresh([old]); var change = old; change.due = t.adding(9); let w = waits("Ethics"); s.batch = [change, w]; expect("work that changes counts once", s.count(of: "Ethics", in: 12) == 2)
        _ = s.rename("Ethics", in: 12, to: "Bioethics"); expect("a rename takes along what waits", s.batch.allSatisfy { $0.subject == "Bioethics" }); s.addAll()
        expect("and it is added under the new name", s.items.count == 2 && s.items.allSatisfy { $0.subject == "Bioethics" } && stands(s, w) && stands(s, old))
    }
    do { let s = fresh(), w = waits("Ethics"); s.batch = [w]; _ = s.rename("Ethics", in: 12, to: "Bioethics"); s.undo(); s.addAll(); expect("after an undone rename it has a place too", stands(s, w)) }
    do { let s = fresh(), w = waits("Pharma", 21); _ = s.begin(21, ["Pharma"]); s.batch = [w]; s.end(21); expect("a semester something waits for stays", s.terms.last?.id == 21); s.addAll(); expect("and takes it as well", stands(s, w)) }
    do {
        let s = fresh(), w = waits("Pharma", 21); _ = s.begin(21, ["Pharma"]); s.batch = [w]; s.undo(); s.addAll(); expect("work of a semester that was undone has a place", s.terms.count == 2 && stands(s, w))
        s.show(.home); expect("with the semester around it", sheet(s).row(.semester(21))?.says == "1 to do"); _ = s.addSubject("Surgery", to: 21); expect("which takes a new subject", sheet(s).row(.subject("Surgery", 21)) != nil && stands(s, w))
    }
    do { let s = fresh(), w = waits(""); s.batch = [w]; says("what waits without a subject is named", sheet(s).row(.subject("", 12))?.rest, "Paper, not added yet"); s.addAll(); expect("and has a line once added", stands(s, w)) }
    do { let s = fresh(), w = waits("Pharma", 51); _ = s.begin(51, ["Pharma"]); s.batch = [w]; s.undo(); s.addAll(); s.show(.home); s.showYear(1); expect("a fifth year with work in it can be reached", s.years == 1...5 && sheet(s).row(.years)?.under.count == 5); for _ in 0..<4 { s.turnYear(true) }; expect("and holds that work", s.shownYear == 5 && sheet(s).lines[w.id]?.on == .subject("Pharma", 51)) }
    do { let s = fresh(); _ = s.rename("Ethics", in: 12, to: "micropara"); expect("a refused rename is not kept", s.renamed.isEmpty); _ = s.rename("Ethics", in: 12, to: " Bioethics "); expect("a rename is kept for her words", s.renamed == [Store.Renamed(from: "Ethics", to: "Bioethics", term: 12)]) }

    // A typed line is seen wherever she is on Home
    do {
        let s = fresh(real.items); s.draft = "Ethics quiz Jan 20"
        func seen(_ name: String, _ where: String) { for g in [wide, least, full] { let p = sheet(s, g), r = p.row(.subject("Ethics", 12)), id = s.typed(s.draft).ghosts[0].id; expect("\(name) at \(Int(g.width))", p.lines[id]?.shown == true && r?.taking == true && r?.subject == `where` && Set(p.rows.map(\.id)).count == p.rows.count && stacked(p) && inside(p) && apart(p)) } }
        seen("a typed line stands under its subject", ""); s.unfold(.semester(11)); seen("it is seen from an older semester", "2nd Semester"); s.showYear(2); seen("and from a year without anything", "1st Year, 2nd Semester")
    }
}
