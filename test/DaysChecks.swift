import Foundation

// Today, the two islands under it, the weeks, and what adding says
func checkDays() {
    let grids = [Grid(width: 1200, height: 800), Grid(width: 820, height: 600), Grid(width: 1728, height: 1050)], g = grids[0]
    func made(_ title: String, _ due: Int? = nil, _ change: (inout Work) -> Void = { _ in }) -> Work { var w = Work(title: title, subject: "Ethics"); w.due = due.map { day(2027, 1, 1).adding($0) }; change(&w); return w }
    func store(_ items: [Work]) -> Store { let s = Store(today: day(2027, 1, 1)); s.items = items; return s }
    func plan(_ s: Store, _ g: Grid) -> Plan { s.plan(g, s.typed(s.draft)) }
    // Rows, deadlines and copies keep apart, and what stands in an island stays inside it
    func sound(_ s: Store) -> Bool {
        grids.allSatisfy { g in
            let p = plan(s, g), copies = p.copies.values.sorted { $0.y < $1.y }
            return stacked(p) && inside(p) && apart(p) && zip(copies, copies.dropFirst()).allSatisfy { $0.y + $0.height <= $1.y + 0.01 }
                && copies.allSatisfy { c in let r = p.row(.early)!; return c.x >= r.x + Grid.hang && c.x + c.width <= r.x + r.width + 0.01 && c.y + c.height <= r.y + r.height + 0.01 && c.words > 100 }
                && p.lines.values.filter { $0.on == .undated && $0.form == .slim && p.row(.undated)?.form == .island }.allSatisfy { l in let r = p.row(.undated)!; return l.x >= r.x + Grid.hang && l.x + l.words <= r.x + r.width + 0.01 && (l.comma || l.words > 60) && l.cells == Cells() }
        }
    }

    // Her imported work on January 1, 2027
    guard let imported = try? Backup.read(URL(fileURLWithPath: "test/work.json")).items else { return expect("her work can be read", false) }
    let s = store(imported), p = plan(s, g), monday = Place.day(day(2027, 1, 4)), early = s.opened.filter(s.isEarly)
    says("nothing is due on January 1", p.row(.today)?.says, "Nothing is due today"); expect("and Today is empty", !p.lines.values.contains { $0.on == .today })
    expect("the early ones stand in their island", early.count == 7 && p.copies.count == Island.few && early.prefix(Island.few).allSatisfy { p.copies[$0.id] != nil }); says("and the rest is counted", p.row(.early)?.rest, "and two more")
    expect("six stand on Monday", p.lines.values.filter { $0.on == monday }.count == 6 && s.opened.count { s.home($0) == monday } == 6)
    expect("none twice", p.order.count == Set(p.order).count && p.order.count == p.lines.count && Set(p.order) == Set(s.opened.map(\.id)))
    expect("the lines of January 1", p.rows.map(\.name) == ["Today", "Start early", "No day yet", "Next week", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"])
    let left = p.row(.early)!, right = p.row(.undated)!; expect("two islands side by side", left.y == right.y && left.height == right.height && left.x == g.left && left.x + left.width == g.subject - 32 && right.x == g.subject && right.x + right.width == g.right && left.y - p.row(.today)!.y - p.row(.today)!.height == 40 && p.rows[3].y - left.y - left.height == 40)
    expect("each deadline can be reached with the keys once", p.stops.count == Set(p.stops).count && p.stops.contains(.line(.early)) && early.prefix(Island.few).allSatisfy { p.stops.contains(.work($0.id)) }); expect("nothing overlaps in any window", sound(s))

    // The copies
    let one = early[0]; s.approach(one.id); let there = plan(s, g); expect("a copy leads to its day", s.unfolded == s.home(one) && there.lines[one.id]?.form == .open && there.copies[one.id] != nil && there.stops.count { $0 == .work(one.id) } == 1 && sound(s)); s.back(); s.back()
    s.tick(one); expect("ticked, it stays until she pauses", plan(s, g).copies[one.id] != nil); s.settling = [:]; expect("then the next one moves up", plan(s, g).copies[one.id] == nil && plan(s, g).copies.count == Island.few); s.undo()
    s.rest(one); expect("not today takes it out", plan(s, g).copies[one.id] == nil && s.home(s.work(one.id)!) == s.home(one)); s.turnDay(to: day(2027, 1, 2)); expect("until tomorrow", s.isEarly(s.work(one.id)!)); s.turnDay(to: day(2027, 1, 1)); s.undo()
    s.unfold(.early); expect("the whole island unfolds, Today stays open", plan(s, g).copies.count == early.count && plan(s, g).row(.today)!.form == .open && plan(s, g).row(.early)!.rest.isEmpty && s.isUnfolded(.early) && sound(s)); s.edit(one.id) { $0.note = "x" }; expect("a change leaves it open", s.unfolded == .early); s.undo(); s.unfold(.early); expect("and folds again", s.unfolded == nil && plan(s, g) == p)
    s.unfold(.undated); let whole = plan(s, g); expect("no day yet unfolds over the full width", whole.row(.undated)!.form == .open && whole.row(.early)!.width == g.right - g.left && whole.lines.values.filter { $0.on == .undated }.allSatisfy { $0.x == g.title } && sound(s)); s.unfold(.undated)

    // Late, alone, empty, many
    let late = made("Late", -2), today = made("Now", 0), soon = made("Soon", 1), bare = made("Bare") { $0.loose = "possible January" }, far = made("Far", 17)
    let few = store([late, today, far]); expect("late work stands under Today", [late, today].allSatisfy { plan(few, g).lines[$0.id]!.on == .today } && plan(few, g).copies.isEmpty); expect("with nothing early and nothing without a day there is no island", plan(few, g).row(.early) == nil && plan(few, g).row(.undated) == nil && sound(few))
    says("a later week has its dates", plan(few, g).rows.first { if case .week = $0.id { true } else { false } }?.name, "January 18 to 24")
    let alone = store([soon]), other = store([bare]); expect("one island alone takes the full width", [(alone, Place.early), (other, .undated)].allSatisfy { s, id in let r = plan(s, g).row(id)!; return r.x == g.left && r.x + r.width == g.right && sound(s) }); expect("a rough date is said", plan(other, g).row(.undated)!.under == ["Bare", "Ethics", "Possible January"])
    says("this week", plan(alone, g).rows.first { if case .week = $0.id { true } else { false } }?.name, "This week"); says("a week over two months", alone.islandWeekName(day(2027, 1, 25).adding(7 * 4)), "February 22 to 28"); says("and with both named", alone.islandWeekName(day(2027, 3, 29)), "March 29 to April 4")
    let dozen = store((0..<12).map { n in made(n % 2 == 0 ? "A name so long that it cannot fit into the half of a small window" : "Paper \(n)") { $0.loose = n % 3 == 0 ? "around the end of January 2027" : "" } } + [soon]), twelve = plan(dozen, g)
    expect("twelve without a day: five named, the others counted", twelve.row(.undated)!.rest == "and seven more" && twelve.lines.values.filter { $0.on == .undated && $0.shown }.count == 5 && sound(dozen)); dozen.unfold(.undated); expect("and all of them once it unfolds", plan(dozen, g).lines.values.filter { $0.on == .undated && $0.form == .full }.count == 12 && sound(dozen))
    dozen.unfolded = nil; dozen.draft = "Lab gown"; expect("one she types is named first", plan(dozen, g).lines[dozen.ghost]?.y == plan(dozen, g).row(.undated)!.y + Island.first && plan(dozen, g).row(.undated)!.taking && sound(dozen)); dozen.clear()
    let started = store([made("Started") { $0.status = "In Progress" }]), both = plan(started, g), it = started.items[0].id; expect("started work without a day stands in both, with one stop", both.copies[it] != nil && both.lines[it]?.on == .undated && both.stops.count { $0 == .work(it) } == 1)
    let year = store((0..<60).map { made("Quiz \($0)", 1 + $0 * 2) }); expect("every day with work has a line", plan(year, g).rows.count { if case .day = $0.id { true } else { false } } == 60 && sound(year))

    // While a list waits
    s.wrote("Pcom report Jan 12\nEthics exam Jan 14\nHealth assessment quiz Wednesday\nbring gloves"); let waiting = plan(s, g)
    expect("under a list every line is folded", waiting.rows.dropFirst().allSatisfy { $0.form == .folded || $0.height == Island.week } && waiting.copies.isEmpty && waiting.row(.early)!.rest == "7 deadlines" && waiting.row(.undated)!.height == g.fold && sound(s)); s.unfold(.early); expect("and Start early can be looked at", plan(s, g).copies.count == 7 && sound(s)); s.back()
    s.cursor = nil; s.back(); s.back(); expect("Escape keeps the list", s.batch.count == 4)
    let ids = Set(s.batch.map(\.id)); s.addAll(); says("adding says where things went", s.toast?.text, "Added four: Wednesday, January 12 and 14, one without a day")
    let report = s.items.first { $0.title == "Report" && ids.contains($0.id) }!; expect("they are new", s.justAdded == ids && s.cells(report, on: s.home(report), .full).state == "New" && s.cells(report, on: .new, .full).state.isEmpty)
    s.approach(report.id); s.back(); expect("until one is opened", s.justAdded.count == 3 && s.cells(report, on: s.home(report), .full).state.isEmpty); s.turnDay(to: day(2027, 1, 2)); expect("or the day ends", s.justAdded.isEmpty)

    // Deletions wait on the list with everything else
    let d = store([late, soon, far, bare]); d.batch = [soon, made("Extra", 3)]; d.erased = [soon.id]; d.addAll(); expect("what is to be deleted goes", d.work(soon.id) == nil && d.items.count == 4 && d.erased.isEmpty && d.justAdded.count == 1); says("and is counted", d.toast?.text, "Added one, deleted one: Monday")
    d.undo(); expect("undo brings it back, still to be deleted", d.items.count == 4 && d.batch.count == 2 && d.erased == [soon.id] && d.isNew(soon.id)); d.batch = [soon]; d.addAll(); says("one alone is named", d.toast?.text, "Deleted \u{201C}Soon\u{201D}")
    d.batch = [far, bare]; d.erased = [far.id, bare.id]; d.addAll(); says("two of them", d.toast?.text, "Deleted two"); expect("an empty list adds nothing", { let n = d.items; d.add([]); return d.items == n }())
    says("many days are not named one by one", d.whereabouts((1...6).map { made("x", $0 * 3) } + [bare]), "Monday to January 19, one without a day"); says("none with a day", d.whereabouts([bare, bare]), "both without a day"); says("three in a month", d.whereabouts([11, 13, 15].map { made("x", $0) }), "January 12, 14 and 16")
    let now = store([]); now.add([today]); says("due today", now.toast?.text, "Added under Today"); now.add([soon]); says("due soon", now.toast?.text, "Added to Saturday, January 2")
    checkDaysAudit()
}

// What the audit found
private func checkDaysAudit() {
    func made(_ title: String, _ n: Int? = 6, _ change: (inout Work) -> Void = { _ in }) -> Work { var w = Work(title: title, subject: "Ethics"); w.due = n.map { t.adding($0) }; w.type = "Test"; change(&w); return w }
    func store(_ items: [Work], _ batch: [Work] = [], _ gone: [Work] = []) -> Store { let s = Store(today: t); s.items = items; s.batch = batch; s.erased = Set(gone.map(\.id)); return s }
    func with(_ w: Work, _ f: (inout Work) -> Void) -> Work { var w = w; f(&w); return w }

    // Days that do not exist
    for x in ["Feb 29", "Feb 30", "Nov 31", "Jan 45"] { let r = read("Ethics quiz \(x)", today: t); expect("\(x) is no day, and its words stay", r.work.due == nil && !r.hasDate && r.work.title == x && r.work.type == "Test") }
    says("February 29 in a leap year", read("Ethics quiz Feb 29", today: day(2028, 1, 5)).work.due?.says(Work.stamp), "2028-02-29"); says("and the next one", read("Ethics quiz Feb 29", today: day(2027, 6, 1)).work.due?.says(Work.stamp), "2028-02-29")

    // Done on what waits
    let quiz = made("Quiz"), timed = with(quiz) { $0.time = "8:00 AM" }, s = store([quiz], [timed, made("New")]), new = s.batch[1]
    s.tick(timed); expect("done on a change marks both", s.items[0].done && s.items[0].time.isEmpty && s.batch[0].done && s.batch[0].time == "8:00 AM" && s.batch.count == 2); s.undo(); expect("in one step", !s.items[0].done && s.batch == [timed, new])
    s.carrying = new.id; s.landing = .done; s.land(new); expect("done on a new one keeps it on the list", s.batch[1].done && s.batch[1].doneOn == t && s.items.count == 1 && s.commands(s.batch[1]) == [.putBack, .leave(keeps: false)]); s.tick(s.batch[1]); expect("and it can be put back", s.batch[1] == new); s.undo(); s.addAll(); expect("it is added as done", s.items.first { $0.id == new.id }?.done == true)
    let bar = store([quiz], [timed]); bar.tick(bar.items[0]); expect("the menu bar too", bar.items[0].done && bar.batch[0].done); let single = store([], [new]); single.tick(new); single.addAll(); says("one alone", single.toast?.text, "Added as done")

    // What is to be deleted
    let d = store([quiz], [quiz], [quiz]); d.remove(quiz); expect("deleting it again does not keep it", d.batch == [quiz] && d.erased == [quiz.id]); expect("keeping it is a command of its own", d.commands(quiz).map(\.rawValue) == ["Keep it"]); says("aloud it goes", d.spoken(quiz), "Quiz, will be deleted, Ethics, Test, due Wednesday"); d.leaveOut(quiz); expect("which does keep it", d.batch.isEmpty && d.items == [quiz]); expect("a new one is only left out", store([], [new]).commands(new).map(\.rawValue) == ["Leave it out"])

    // What changes
    func was(_ f: (inout Work) -> Void, _ old: Work? = nil) -> String? { let o = old ?? made("Quiz", 5) { $0.time = "9:00 AM" }; let n = with(o, f); return store([o], [n]).changed(n) }
    says("another day", was { $0.due = t.adding(9) }, "was Jan 5"); says("another time", was { $0.time = "8:00 AM" }, "was 9:00 AM"); says("another name", was { $0.title = "Exam" }, "new name"); says("a note", was { $0.note = "x" }, "note added"); says("nothing", was { _ in }, "no change"); says("no day before", was({ $0.due = t }, made("Quiz", nil)), "had no day"); says("tomorrow", was({ $0.due = t }, made("Quiz", 1)), "was tomorrow")
    let both = with(made("Quiz", 5) { $0.time = "9:00 AM" }) { $0.time = "10:30 AM" }, b = store([with(both) { $0.time = "11:30 AM" }], [both]), wide = Grid(width: 1200, height: 800), cell = b.plan(wide, b.typed("")).lines[both.id]!.cells.state
    says("the change stands alone", cell, "Was 11:30 AM"); says("its time beside its type", b.plan(wide, b.typed("")).lines[both.id]!.cells.kind, "Test, 10:30 AM"); let tight = Grid(width: 820, height: 600); expect("every change fits the smallest window", ["New status", "Was tomorrow", "Was 11:30 AM", "Was Sep 30", "New priority"].allSatisfy { Ruler.width($0, Grid.small) <= tight.right - tight.due }); says("aloud it is changed", b.spoken(both), "Changed: Quiz, Ethics, Test, due Tuesday, 10:30 AM, was 11:30 AM")

    // A note is a step of its own
    let n = store([made("A"), made("B")]), one = n.items[0], two = n.items[1]; n.edit(two.id) { $0.priority = "High" }; n.approach(one.id); for c in ["h", "i"] { n.jot(c) }; n.undo(); expect("undo while writing takes the note back and nothing else", n.items[0].note.isEmpty && n.items[1].priority == "High")
    n.jot("h"); n.edit(one.id) { $0.priority = "High" }; n.note(one.id, "h more"); n.open = nil; n.undo(); expect("words after a change are a step too", n.items[0].note == "h" && n.items[0].priority == "High"); n.undo(); expect("then the change", n.items[0].note == "h" && n.items[0].priority == "Medium"); n.undo(); expect("then the first words", n.items[0] == one)
    let w = store([], [new]); w.approach(new.id); w.jot("x"); w.back(); w.undo(); expect("a note on the list as well", w.batch == [new])

    // The planner and the list
    let late = made("Late", -2), moved = with(late) { $0.time = "8:00 AM"; $0.priority = "Low" }, p = store([late, made("Later", -1)], [moved]); p.tickAll(p.late); p.addAll(); expect("all late ones stay done once the list is added", p.items.allSatisfy(\.done) && p.items[0].time == "8:00 AM"); p.undo(); p.undo(); expect("and both steps go back", p.items[0] == late && p.batch == [moved])
    p.change(nil) { $0[0].priority = "High" }; expect("a change in the planner reaches the one that waits", p.batch[0].priority == "High" && p.batch[0].time == "8:00 AM"); p.undo(); expect("and leaves it again", p.batch == [moved])
    let e = store([quiz], [new]); e.edit(quiz.id) { $0.priority = "High" }; e.edit(new.id) { $0.priority = "Low" }; e.undo(); expect("undo takes back a change on the list first", e.batch == [new] && e.items[0].priority == "High"); e.undo(); expect("then the one in the planner", e.items == [quiz])

    // Marks, a backup, the viewer, and what was new
    let a = made("A"), c = made("B"), u = store([a, c], [a], [a]); u.addAll(); u.batch = [c]; u.erased = [c.id]; u.undo(); expect("undo keeps what was marked since", u.batch.count == 2 && u.erased == [a.id, c.id])
    let from = store([a, c], [a, new], [a]); from.lessons = [.init(heard: "x", meant: "y")]; let saved = from.backup, to = store([quiz], [timed]); try? to.restore(saved); expect("a backup brings its list, its marks and her corrections", to.items == [a, c] && to.batch == [a, new] && to.erased == [a.id] && to.lessons == from.lessons); to.undo(); expect("undoing that brings back hers", to.items == [quiz] && to.batch == [timed] && to.erased.isEmpty && to.lessons.isEmpty)
    let v = store([a]); v.attach([URL(string: "https://example.com/a")!], to: a.id); v.viewing = v.items[0].files[0].id; v.undo(); expect("the viewer closes when its file goes", v.viewing == nil); v.batch = [new]; v.addAll(); v.undo(); expect("what is not there is not new", v.justAdded.isEmpty)

    // Dropped on Start early
    func drop(_ w: Work, _ p: Place) -> Store { let s = store([w]); s.carrying = w.id; s.landing = p; s.land(w); return s }
    let l = drop(late, .early); expect("a late one stays under Today", l.items == [late] && l.toast?.undo == false); says("and says why", l.toast?.text, "It is past its date, so it stays"); l.undo(); expect("without a step", l.items == [late])
    let soon = made("Soon", 1), stays = drop(soon, .early); expect("one that stands there already is left alone", stays.toast == nil && stays.items == [soon]); expect("any other is started", drop(made("Far", 20), .early).items[0].status == "In Progress")

    // The island in the smallest window, and its keys
    let least = Grid(width: 820, height: 600), i = store([soon, made("Reflection", nil) { $0.loose = "around January 2027" }] + (0..<6).map { made("Paper \($0)", nil) }), pl = i.plan(least, Typed()), r = pl.row(.undated)!; expect("a rough date is whole and the subject gives way", r.under.contains("Around January 2027") && Ruler.width("Around January 2027", Grid.small) <= (r.width - Grid.hang) * Island.side && r.under[r.under.firstIndex(of: "Around January 2027")! - 1].isEmpty)
    i.cursor = .line(.undated); expect("No day yet is a stop", pl.stops.contains(.line(.undated)) && pl.point(i.cursor, least)!.x == r.x - 11); i.enter(); expect("which Return unfolds", i.unfolded == .undated && i.plan(least, Typed()).lines.values.count { $0.on == .undated } == 7)

    // What she says and what she does, undone from the newest to the oldest
    let (o, mouth) = talking([a]); o.edit(a.id) { $0.priority = "High" }
    mouth.say("Ethics quiz on January 14."); _ = until { o.batch.count == 1 }; let heard = o.batch.first?.id ?? UUID(); o.edit(heard) { $0.priority = "Low" }; mouth.say("Ethics quiz on January 14. Move the ethics quiz to January 20."); _ = until { o.batch.first?.due == day(2027, 1, 20) }; o.endTalk(); _ = until { o.talk == nil }
    expect("an order after a change by hand", o.work(heard)?.due == day(2027, 1, 20)); o.undo(); expect("the order goes back first", o.work(heard)?.due == day(2027, 1, 14) && o.work(heard)?.priority == "Low" && o.items[0].priority == "High"); o.undo(); expect("then the change by hand", o.work(heard)?.priority == "Medium" && o.items[0].priority == "High"); o.undo(); expect("then the planner", o.items == [a] && o.batch.count == 1)
    let (q, lips) = talking([a]); q.edit(a.id, "Moved") { $0.due = t.adding(20) }; lips.say("Ethics quiz on January 14."); _ = until { q.batch.count == 1 }; q.endTalk(); _ = until { q.talk == nil }; q.undo(); expect("without an order the planner goes back, and it says so", q.items == [a] && q.batch.count == 1 && q.toast?.text == "Undid: Moved" && q.toast?.undo == false)

    // A new name taken back
    let (x, speaks) = talking([a]); speaks.say("Ethics quiz on January 14."); _ = until { x.batch.count == 1 }; _ = x.rename("Ethics", in: 12, to: "Wellness"); let entry = Store.Renamed(from: "Ethics", to: "Wellness", term: 12); if x.renamed.isEmpty { x.renamed = [entry] }
    x.edit(x.batch[0].id) { $0.type = "Exam" }; x.undo(); var later = x.batch[0]; later.time = "8:00 AM"; x.batch = [later]; x.undo()
    expect("only the name goes back", x.batch.first?.subject == "Ethics" && x.batch.first?.time == "8:00 AM" && x.items == [a] && x.renamed.isEmpty && x.subject("Ethics", 12) != nil)

    // Started, done, and the app opened again
    let file = dir.appending(path: "before/Work.json"), k = Store(file: file, today: t), begun = made("Begun") { $0.status = "In Progress" }; k.items = [begun, a]; k.tick(begun); k.tickAll([a]); let again = Store(file: file, today: t); again.tick(again.items[0]); again.tick(again.items[1]); expect("put back after a restart it is still started", again.items == [begun, a])
    let fin = store([], [with(new) { $0.due = nil }]); fin.tick(fin.batch[0]); says("a waiting one that is done says so", fin.cells(fin.batch[0], on: .new, .full).state, "Done")
}
