import Foundation

// What lies in front of the planner: its words, its edge, and that nothing on it covers anything else
func checkFront() {
    let sizes = [Grid(width: 820, height: 600), Grid(width: 1000, height: 700), Grid(width: 1200, height: 800), Grid(width: 1728, height: 1050)]
    func work(_ i: Int) -> Work { var w = Work(title: "Reflection paper \(i)", subject: "Ethics"); w.type = "Assignment"; w.due = day(2027, 1, 14); return w }
    func waiting(_ n: Int) -> Store { let s = Store(today: t); s.items = (0..<9).map { i in var w = work(100 + i); w.due = t.adding(i); return w }; s.batch = (0..<n).map(work); return s }
    func plan(_ s: Store, _ g: Grid = Grid(width: 1200, height: 800)) -> Plan { s.plan(g, s.typed(s.draft)) }

    for (n, add, leave, enter) in [(1, "Add it to my planner", "Throw it away", "Return adds it to your planner"), (2, "Add both to my planner", "Throw both away", "Return adds both to your planner"), (4, "Add all four to my planner", "Throw all four away", "Return adds all four to your planner")] {
        let s = waiting(n), r = plan(s).rows[0]
        expect("a list of \(n) has a name and no number", r.id == .new && r.number.isEmpty && r.name == "New" && r.detail == "not in your planner yet")
        says("the buttons for \(n)", [r.subject, r.due].joined(separator: " / "), "\(add) / \(leave)"); says("Return for \(n)", s.promise, enter)
        says("where \(n) go", r.rest, n == 1 ? "It goes to its own day." : "Each one goes to its own day.")
    }
    let mixed = waiting(3); var later = mixed.items[8]; later.due = day(2027, 1, 20); let gone = mixed.items[7]; mixed.batch += [later, gone]; mixed.erased = [gone.id]
    says("a mixed list says it", plan(mixed).rows[0].subject, "Add three, change one, delete one"); says("Return says it too", mixed.promise, "Return adds three, changes one, deletes one"); says("throwing it away deletes nothing", plan(mixed).rows[0].due, "Throw the list away")
    expect("what will be deleted says so", plan(mixed).lines[gone.id]!.cells.remark == "Will be deleted" && plan(mixed).lines[gone.id]!.on == .new)
    mixed.batch = [gone]; says("one to delete", mixed.adding, "Delete it from my planner"); mixed.erased = []; mixed.batch = [later]; says("one to change", mixed.adding, "Change it in my planner"); says("named for what it is", plan(mixed).rows[0].name, "Changes")

    let bare = waiting(0); bare.batch = [Work(title: "Recitation", subject: "")]; let asks = plan(bare).lines[bare.batch[0].id]!.cells; expect("without a subject and a day it asks", asks.subject == "Subject?" && asks.due == "Day?")
    let pasted = waiting(0); pasted.understoodLast = "old"; pasted.wrote("Pcom report Jan 12\nEthics exam Jan 14"); expect("a pasted list looks like a spoken one", plan(pasted).rows[0].subject == "Add both to my planner" && plan(pasted).edge != nil && plan(pasted).rows[0].says.isEmpty)

    let talks = waiting(2); talks.talk = Talk(stage: .listening); talks.spoken = talks.batch[1].id; expect("while she speaks there are no buttons", plan(talks).rows[0].subject.isEmpty && plan(talks).rows[0].due.isEmpty)
    expect("the caret stands before what she speaks of", talks.pointed == .work(talks.batch[1].id)); talks.understoodLast = "Changed the day"; says("what was understood stands under the list", plan(talks).rows[0].says, "Changed the day"); talks.question = "Which quiz?"; says("a question comes first", plan(talks).rows[0].says, "Which quiz?")
    talks.batch = []; says("without a list the question stands at the top", talks.promise, "Which quiz?"); talks.talk = nil; expect("afterwards the caret is hers again", talks.pointed == nil)
    talks.talk = Talk(stage: .opening, fetched: 0.4); says("the speech files", talks.promise, "Getting English speech files, once: 40 percent"); talks.talk = Talk(stage: .listening, fetched: 1); says("and only until they are there", talks.fetching, nil)

    let look = waiting(2); look.show(.days); expect("the planner lies behind", !look.looksBehind(plan(look))); look.cursor = .work(look.batch[0].id); expect("a caret on the list leaves it there", !look.looksBehind(plan(look))); look.cursor = .line(.today); expect("a caret in the planner brings it up", look.looksBehind(plan(look))); look.cursor = nil; look.unfold(.today); expect("a click too", look.looksBehind(plan(look))); look.batch = []; expect("without a list nothing lies in front", plan(look).edge == nil)

    let long = "Bring the graphing paper, two pens and the signed form, and read the chapters on vital signs before the lab starts. "
    for g in sizes { for n in [1, 4, 12] { for form in ["listed", "open", "speaking"] {
        let s = waiting(n), name = "\(n) \(form) at \(Int(g.width))"
        let three = (1...9).map { String(repeating: long, count: $0) }.first { Ruler.rows($0, Grid.small, g.columns(.list).title.width, most: 40) >= 3 }!
        s.batch[0].note = three; s.batch[n - 1].time = "8:00 AM"; s.batch[n - 1].title = "A name so long that it has to take a second line somewhere on this sheet, whatever the size of the window is"
        s.understoodLast = "Changed \u{201C}cruise about vitamin signs\u{201D} to \u{201C}coverage about vital signs\u{201D}. " + long; s.aside.left = [long, "I am tired"]
        if form == "open" { s.open = s.batch[0].id }; if form == "speaking" { s.talk = Talk(stage: .listening) }
        let p = plan(s, g), r = p.rows[0], l = s.batch.map { p.lines[$0.id]! }, wide = g.right - g.left - Grid.hang, end = l.map { $0.y + $0.height }.max()! - r.y
        expect("\(name): stacked, inside, apart", stacked(p) && inside(p) && apart(p))
        expect("\(name): inside the window", l.allSatisfy { $0.x >= g.left && $0.x + $0.width <= g.right + 0.01 && $0.words == g.columns(.list).title.width })
        expect("\(name): the edge is 20 below, the planner 28 further", p.edge == r.y + r.height + 20 && p.rows[1].y == p.edge! + 28)
        let said = r.saysAt + CGFloat(Ruler.rows(r.says, Grid.small, wide - Store.undoing, most: Compositor.told) - 1) * Grid.note
        let more = r.more.map { CGFloat(Ruler.rows($0, Grid.small, wide, most: Compositor.told)) * Grid.note + 4 }.reduce(r.moreAt - Grid.note, +)
        expect("\(name): the words come under the deadlines", r.saysAt - Grid.small >= end && (r.more.isEmpty ? r.height >= said : r.moreAt - Grid.small >= said && r.height >= more))
        if form != "speaking" { expect("\(name): the buttons come last", r.restAt >= more && r.restAt + Store.buttons + 20 < r.height && Ruler.width(r.subject, Grid.small) + Ruler.width(r.due, Grid.small) + 80 <= wide) }
        expect("\(name): Remove has its own room", g.right - g.columns(.list).all.last!.end >= Ruler.width("Remove", Grid.small))
    } } }

    // In the place of older checks
    let line = waiting(0); line.items = []; line.draft = "Funda quiz Tuesday, Pcom report Friday"; says("Return says what it does with a typed pair", line.promise, "Return adds both to your planner"); line.clear()
    line.wrote("Pcom report Jan 12\n\n Ethics exam Friday 8am \nbring gloves"); expect("each line is a deadline of the list", line.batch.count == 3 && line.promise == "Return adds all three to your planner" && plan(line).rows[0].id == .new && plan(line).rows[0].number.isEmpty)
    let (s, mouth) = talking(); mouth.say("Ethics quiz on Friday. And a Pathfit report on Monday"); expect("while she speaks the days stand behind the list", until { s.batch.count == 2 } && plan(s).rows[0].id == .new && plan(s).lines.values.allSatisfy { $0.form != .open })
    s.back(); expect("Escape ends the listening, the list stays", until { s.talk == nil } && mouth.shut == 1 && s.batch.count == 2 && s.promise == "Return adds both to your planner"); expect("then the buttons are there", plan(s).rows[0].subject == "Add both to my planner" && plan(s).rows[0].due == "Throw both away")
    let moved = said("The Pcom quiz is moved to January 11."), old = moved.items.first { $0.subject == "Purposive Communication" && !$0.done }!; expect("a moved deadline stays the same one", moved.batch.map(\.id) == [old.id] && moved.batch[0].due == day(2027, 1, 11) && moved.batch[0].note == old.note && moved.promise == "Return changes it in your planner")
    says("one new and one changed", said("The Funda RLE retdem is on January 20. I have an ethics quiz on January 14.").promise, "Return adds one, changes one")

    // Where the new ones really go
    func going(_ due: [Date?], _ old: Bool = false) -> String { let s = waiting(0); s.batch = due.enumerated().map { i, d in var w = work(i); w.due = d; return w }; if old { var w = s.items[8]; w.time = "8:00 AM"; s.batch.append(w) }; let r = plan(s, sizes[0]).rows[0]; expect("\(r.rest) fits", Ruler.width(r.rest, Grid.small) <= sizes[0].right - sizes[0].title); return r.rest }
    let far = day(2027, 1, 14)
    says("one without a day", going([nil]), "It has no day yet."); says("one due today", going([t]), "It goes under Today."); says("a late one", going([t.adding(-2)]), "It goes under Today.")
    says("two without a day", going([nil, nil]), "None has a day yet."); says("two for today", going([t, t]), "Each one goes under Today."); says("some of each", going([far, far, t, nil]), "Two go to their own day, one goes under Today, one has no day yet.")
    says("beside a change", going([nil], true), "What is new has no day yet."); says("and of several kinds", going([far, nil], true), "Of what is new, one goes to its own day, one has no day yet.")

    // Carried from the list
    let drag = waiting(2); drag.carrying = drag.batch[0].id; drag.landing = .new; says("over its own list it stays", drag.promise, "Let go to leave it here"); drag.landing = .done; says("over what is done", drag.promise, "Let go to mark it as done"); drag.landing = .today
    drag.carrying = drag.items[5].id; drag.landing = .new; says("the list takes nothing from the planner", drag.promise, "This line cannot take it")

    for page in Page.allCases { let s = waiting(2); s.page = page; let p = plan(s)
        expect("on \(page.rawValue) every place of the planner brings it up, and none of the list", p.stops.allSatisfy { st in s.cursor = st; if case .work(let id) = st, s.isNew(id) { return !s.looksBehind(p) }; return s.looksBehind(p) })
    }
    for g in sizes { expect("a subject's name ends before the titles at \(Int(g.width))", g.left + g.naming <= g.title - Grid.gap && g.naming > 100) }
    let wait = waiting(1); wait.talk = Talk(); says("until it hears her it says so", wait.promise, "Getting ready to listen"); wait.talk?.stage = .listening; says("then Return ends it", wait.promise, "Return when you are done")
    let speaks = waiting(3); speaks.talk = Talk(stage: .listening); speaks.spoken = speaks.batch[0].id; let keys = plan(speaks).stops
    func target(_ i: Int) -> Bool { speaks.pointed == .work(speaks.batch[i].id) && speaks.chosen?.id == speaks.batch[i].id }
    expect("the keys act on the deadline she speaks of", target(0)); speaks.step(1, in: keys); expect("Down goes on from there, with the caret and the keys", target(1)); speaks.enter(); expect("and the right arrow opens that one", speaks.open == speaks.batch[1].id); speaks.open = nil; speaks.cursor = nil; expect("without a choice it is hers to speak of again", target(0)); speaks.enter(); expect("which the right arrow opens too", speaks.open == speaks.batch[0].id)
    let told = waiting(0); told.toast = Toast(text: "Which quiz?", undo: false); told.wrote("Pcom report Jan 12\nEthics exam Jan 14"); expect("a pasted list takes an old question away", told.toast == nil && told.promise == "Return adds both to your planner")
    for (page, line, want) in [(Page.week, "Ethics quiz Mar 5", day(2027, 3, 5)), (.month, "Ethics quiz Mar 5", day(2027, 3, 5)), (.week, "Ethics quiz Jan 20", day(2027, 1, 20))] {
        let s = waiting(0); s.page = page; s.draft = line; let before = Weeks.start(s.typed(line).ghosts[0].due!); s.submit(); let id = s.items.last!.id, p = plan(s)
        expect("\(line) stays on show on \(page.rawValue)", s.draft.isEmpty && monthStart(s.showing) == monthStart(want) && (page == .month || Weeks.start(s.showing) == before) && p.lines[id] != nil && p.slots.contains { $0.day == want })
    }
    let here = waiting(0); here.page = .month; here.shownDay = day(2027, 2, 10); here.draft = "Ethics quiz Mar 2"; here.submit(); expect("a day the month shows already turns no page", here.shownDay == day(2027, 2, 10))

    let past = Store(today: t); past.items = real.items; past.page = .home; past.cursor = .line(.semester(11)); past.enter(); let shown = plan(past).stops, at = past.cursor.flatMap(shown.firstIndex)
    expect("into an older semester the caret stands on its first subject", past.semester == 11 && at != nil && { if case .line(.subject(_, 11)) = past.cursor { true } else { false } }()); past.step(1, in: shown); expect("and Down goes on from there", at.map { past.cursor == shown[$0 + 1] } ?? false)

    func light(_ f: Int, _ b: Int, _ o: Double) -> Double { [(16, 0.2126), (8, 0.7152), (0, 0.0722)].reduce(0) { sum, c in let v = (Double(f >> c.0 & 255) * o + Double(b >> c.0 & 255) * (1 - o)) / 255; return sum + c.1 * (v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)) } }
    for (f, b) in [(0x3C3C41, 0xF0F0F2), (0xD2D2D8, 0x101011)] { let x = light(f, b, Store.dimmedLess), y = light(b, b, 1), r = (max(x, y) + 0.05) / (min(x, y) + 0.05); expect("with more contrast soft words behind the edge can be read: \(r)", r >= 4.5) }
    let kept = waiting(2); kept.move(kept.items[8].id, to: day(2027, 1, 20)); kept.understoodLast = "Changed the day"; for _ in 0..<3 { _ = kept.undoSaid() }; expect("Undo under the list leaves older planner work alone", kept.items[8].due == day(2027, 1, 20) && kept.batch.count == 2)
}
