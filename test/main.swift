import AppKit
// Checks without a window, against December 31, 2026 (a Thursday)
setvbuf(stdout, nil, _IOLBF, 0)
let t = day(2026, 12, 31); var bad = 0, ran = 0
func expect(_ name: String, _ ok: Bool) { ran += 1; if !ok { bad += 1; print("FAIL", name) } }
func says(_ name: String, _ got: String?, _ want: String?) { expect("\(name)\n  got  \(got ?? "-")\n  want \(want ?? "-")", got == want) }

// Reading a typed line
func check(_ line: String, _ want: String, _ terms: [Term] = Term.standard) {
    let w = read(line, today: t, terms: terms).work; says(line, "\(w.title)|\(w.subject)|\(w.part)|\(w.type)|\(w.priority)|\(w.due?.says("yyyy-MM-dd") ?? "-")|\(w.time)", want)
}
check("Funda quiz Jan 5 high", "Quiz|Fundamentals of Nursing||Test|High|2027-01-05|")
check("Funda quiz drug dosage Tuesday 8am high", "Drug dosage|Fundamentals of Nursing||Test|High|2027-01-05|8:00 AM")
check("Pcom report Jan 12", "Report|Purposive Communication||Reporting|Medium|2027-01-12|")
check("Ethics exam Friday 8am", "Exam|Ethics||Exam|Medium|2027-01-01|8:00 AM")
check("health assessment RLE retdem vital signs jan 11 very high", "Vital signs|Health Assessment|RLE|Retdem|Very High|2027-01-11|")
check("bring gloves para sa lab bukas ha", "Bring gloves para sa ha||Lab||Medium|2027-01-01|")
check("micropara lec quiz tomorrow", "Quiz|Micropara|LEC|Test|Medium|2027-01-01|")
check("econ hw Dec 30", "Hw|Health Economics||Assignment|Medium|2027-12-30|")
check("pathfit reporting jan 45", "Jan 45|Pathfit||Reporting|Medium|-|")
check("e-book", "E-book||||Medium|-|"); check("", "||||Medium|-|"); check("latest highlights", "Latest highlights||||Medium|-|")
check("ethics quiz sa Biyernes", "Quiz|Ethics||Test|Medium|2027-01-01|")
for w in ["tue", "tues", "tuesday"] { check("ethics quiz \(w)", "Quiz|Ethics||Test|Medium|2027-01-05|") }
check("Community health nursing case presentation", "Community health nursing case presentation|||Reporting|Medium|-|")
let next = Term.standard + [Term(id: 21, subjects: [Subject("Maternal and Child Nursing"), Subject("Pharmacology")])]
check("mcn quiz Jan 8", "Quiz|Maternal and Child Nursing||Test|Medium|2027-01-08|", next); check("pharma worksheet", "Worksheet|Pharmacology||Assignment|Medium|-|", next); check("ethics paper friday", "Paper|Ethics||Assignment|Medium|2027-01-01|"); check("buy the funda manual", "Buy the manual|Fundamentals of Nursing|||Medium|-|"); check("midterm ethics jan 18", "Midterm|Ethics||Exam|Medium|2027-01-18|")
expect("a subject of an earlier semester brings its semester along", read("funda quiz", today: t, terms: next).work.term == 12 && read("biochem quiz", today: t).work.term == 11 && read("quiz", today: t, terms: next).work.term == 21)

check("ethics quiz friday 10:30pm", "Quiz|Ethics||Test|Medium|2027-01-01|10:30 PM")
expect("a time has one form", clocked("8am") == "8:00 AM" && clocked("10:30 pm") == "10:30 PM" && clocked("8:00 AM") == "8:00 AM" && clocked("after lunch") == "after lunch" && clocked("") == "")
expect("and its place in the day", ["12:15 AM", "8:00 AM", "1:30 PM", "13:45", "after lunch", ""].map { x in var w = Work(title: "x", subject: ""); w.time = x; return w.clock } == [15, 480, 810, 825, 1440, 1440])

// Rambles, from a file that anyone can add to: what she says, "- " a deadline it gives, "? " what gives none, "." when she says that this is all
func told(_ w: Work, _ moved: Bool) -> String { "- " + ([w.title, w.course, w.type, w.due?.says("EEE MMM d") ?? w.loose, w.time, w.priority == "Medium" ? "" : w.priority, w.status == "Not Started" ? "" : w.status, w.note].filter { !$0.isEmpty } + (moved ? ["moved"] : [])).joined(separator: " | ") }
for p in try String(contentsOfFile: "test/rambles.txt", encoding: .utf8).components(separatedBy: "\n\n") where !p.isEmpty {
    let l = p.split(separator: "\n").map(String.init), r = ramble(l[0], today: t)
    says(l[0], (r.works.map { told($0, r.moved.contains($0.id)) } + r.left.map { "? \($0)" } + (r.ended ? ["."] : [])).joined(separator: "\n"), l.dropFirst().joined(separator: "\n"))
}
// The same for lines she types
let typing = Store(today: t); typing.items = []
for p in try String(contentsOfFile: "test/lines.txt", encoding: .utf8).components(separatedBy: "\n\n") where !p.isEmpty {
    let l = p.split(separator: "\n").map(String.init); says("typed: " + l[0], typing.typed(l[0]).ghosts.map { told($0, false) }.joined(separator: "\n"), l.dropFirst().joined(separator: "\n"))
}
says("a third one does not disturb the first two before it has a day", typing.typed("Funda quiz Tuesday, Pcom report Friday, ethics quiz").ghosts.map { told($0, false) }.joined(separator: "\n"), "- Quiz | Fundamentals of Nursing | Test | Tue Jan 5\n- Report | Purposive Communication | Reporting | Fri Jan 8\n- Quiz | Ethics | Test")
typing.draft = "Funda quiz Tuesday, Pcom report Friday"; let pair2 = typing.typed(typing.draft).ghosts; expect("each keeps its identity while she types", pair2.map(\.id) == typing.typed(typing.draft + " 8am").ghosts.map(\.id) && Set(pair2.map(\.id)).count == 2 && pair2[0].id == typing.ghost)
typing.leaveOut(pair2[0]); expect("one of them left out, the other waits on a list", typing.batch.map(\.subject) == ["Purposive Communication"] && typing.draft.isEmpty)
typing.draft = "Funda quiz Tuesday, ethics quiz Friday"; says("onto the list", typing.promise ?? "", "Return puts both on the list"); typing.submit(); expect("where they join the others", typing.batch.count == 3 && Set(typing.batch.map(\.id)).count == 3); typing.leaveAllOut()
typing.draft = "Funda quiz Tuesday, Pcom report Friday"; typing.submit(); expect("without a list they go on the sheet in one step", typing.items.count == 2 && typing.draft.isEmpty); typing.undo(); expect("and come off it in one", typing.items.isEmpty)
expect("every pattern of the reader can be read", Pattern.broken.isEmpty)
let mended = Hearing.mend("Can you add a P com quiz, a Thunder test and a skin test for micro para", Term.standard); says("her words are found by their sound", mended, "Can you add a Pcom quiz, a Funda test and a skin test for Micropara")

// Started early, done, and back
let s = Store(today: t); var a = Work(title: "A", subject: "Ethics"); a.type = "Retdem"; a.due = day(2027, 1, 4); s.items = [a]; let twelfth = day(2027, 1, 12)
expect("a retdem four days out can be started, and stands on its day", s.now.count == 1 && s.isEarly(a) && s.home(a) == .day(day(2027, 1, 4))); s.tick(a); expect("ticking sets Passed and today", s.items[0].status == "Passed" && s.items[0].doneOn == t && s.opened.isEmpty)
s.undo(); expect("undo puts it back", s.items == [a]); s.move(a.id, to: twelfth); expect("moved later, it stands on its day", s.now.isEmpty && s.home(s.items[0]) == .day(twelfth)); s.lead["Retdem"] = 14; expect("more days in advance bring it back", s.now.count == 1); s.lead["Retdem"] = 5
s.turnDay(to: day(2027, 1, 20)); expect("a passed date is late and under Today", s.late.count == 1 && s.now.count == 1 && s.state(s.items[0]) == "8 days late"); s.rest(s.items[0]); expect("late work stays there, with the reason", s.now.count == 1 && s.toast?.undo == false)
let m = Store(today: t); var plain = Work(title: "Plain", subject: "Ethics"), begun = plain; plain.due = t.adding(9); begun.id = UUID(); begun.title = "Begun"; begun.status = "In Progress"; m.items = [plain, begun]
func now(_ w: Work) -> Work { m.work(w.id)! }
m.start(now(plain)); expect("work she starts is under Start early", now(plain).status == "In Progress" && m.isEarly(now(plain)) && m.toast?.text == "Under Start early, in progress"); m.rest(now(plain)); expect("and is only on its day again", now(plain).status == "Not Started" && !m.isNow(now(plain)) && m.home(now(plain)) == .day(t.adding(9)) && m.toast?.text == "Off Start early until January 7")
m.tick(now(begun)); m.tick(now(begun)); expect("putting work back keeps that it was started", now(begun).status == "In Progress")
var soon = Work(title: "Soon", subject: "Ethics"); soon.due = t.adding(2); m.items = [soon]; m.rest(soon); expect("not today", !m.isNow(m.items[0]) && m.toast?.text == "Off Start early until tomorrow"); m.turnDay(to: t.adding(1)); expect("and back the next day", m.isNow(m.items[0])); m.turnDay(to: t)
m.items = [soon]; m.setStatus(soon, "On Hold"); expect("work on hold waits for its day", m.home(m.items[0]) == .day(t.adding(2))); m.turnDay(to: t.adding(3)); expect("but not past it", m.home(m.items[0]) == .today && m.state(m.items[0]) == "1 day late, on hold"); m.turnDay(to: t)
func home(_ due: Date?, _ loose: String = "") -> Place { var w = Work(title: "x", subject: ""); w.due = due; w.loose = loose; return m.home(w) }
expect("every day has its own line", home(t.adding(1)) == .day(t.adding(1)) && home(t.adding(140)) == .day(t.adding(140)) && home(t) == .today && home(t.adding(-3)) == .today && home(nil) == .undated && home(nil, "around January") == .undated)
m.items = (0..<4).map { n in var w = Work(title: "L\(n)", subject: ""); w.due = t.adding(-n - 1); return w }; m.tickAll(m.late); expect("late work goes in one step", m.opened.isEmpty && m.toast?.text == "Marked four as done"); m.undo(); expect("and comes back in one", m.late.count == 4)
m.items = [("late", -1), ("due", 0), ("soon", 1), ("far", 9)].map { n, d in var w = Work(title: n, subject: ""); w.due = t.adding(d); return w }; expect("only what would change something is offered", m.items.map { m.commands($0).first! } == [.file, .file, .rest, .start] && m.items.allSatisfy { m.commands($0).suffix(3) == [.file, .link, .delete] })
m.items = ["1:30 PM", "", "8:00 AM"].map { x in var w = Work(title: x, subject: ""); w.due = t.adding(5); w.time = x; return w }; expect("a day is in the order of its times", m.opened.map(\.time) == ["8:00 AM", "1:30 PM", ""])

// The sheet keeps its places until the ticking stops
var countdown = UpdateCountdown()
expect("automatic updates wait eight safe seconds", !countdown.advance(at: 0, automatic: true, safe: true) && countdown.remaining == 8 && !countdown.advance(at: 7.99, automatic: true, safe: true))
expect("editing resets the countdown", !countdown.advance(at: 8, automatic: true, safe: false) && countdown.remaining == nil && !countdown.advance(at: 9, automatic: true, safe: true))
expect("manual mode cancels pending restarts", !countdown.advance(at: 18, automatic: false, safe: true) && countdown.remaining == nil)
expect("enabling again waits the full interval", !countdown.advance(at: 20, automatic: true, safe: true) && countdown.advance(at: 28, automatic: true, safe: true))
let guarded = Store(today: t)
expect("idle planner can restart", guarded.canRestart)
guarded.draft = "pending"
expect("unfinished typing prevents restart", !guarded.canRestart)
guarded.draft = ""; guarded.talk = Talk()
expect("recording prevents restart", !guarded.canRestart)
guarded.talk = nil; guarded.problem = "save failed"
expect("save errors prevent restart", !guarded.canRestart)

let real = Store(today: t); real.items = try Backup.read(URL(fileURLWithPath: "test/work.json")).items; let jan4 = Place.day(day(2027, 1, 4)), jan6 = Place.day(day(2027, 1, 6))
let wide = Grid(width: 1200, height: 800), least = Grid(width: 820, height: 600), full = Grid(width: 1728, height: 1050); func sheet(_ s: Store, _ g: Grid = wide) -> Plan { s.plan(g, s.typed(s.draft)) }
let first = sheet(real), hand = real.now[0]; real.tick(hand); expect("nothing moves while she ticks", sheet(real).lines == first.lines); RunLoop.main.run(until: .now + 1.3); expect("then it joins what is done", real.settling.isEmpty && sheet(real).lines[hand.id]!.on == .done); real.undo(); expect("undo returns every place", sheet(real) == first)

// The plan
func stacked(_ p: Plan) -> Bool {
    // One below the other, or side by side as the two islands are
    func beside(_ a: Row, _ b: Row) -> Bool { a.x + a.width <= b.x + 0.01 && a.y == b.y && a.height == b.height }
    return zip(p.rows, p.rows.dropFirst()).allSatisfy { beside($0, $1) || $1.y >= $0.y + $0.height - 0.01 }
}
func inside(_ p: Plan) -> Bool { p.order.allSatisfy { id in let l = p.lines[id]!, r = p.row(l.on)!; return l.y >= r.y && l.y + l.height <= r.y + r.height + 0.01 } }
func apart(_ p: Plan) -> Bool { p.rows.allSatisfy { r in let l = p.order.map { p.lines[$0]! }.filter { $0.on == r.id && $0.shown }; return zip(l, l.dropFirst()).allSatisfy { $0.form == .folded ? $0.x + $0.width <= $1.x + 3 : $0.y + $0.height <= $1.y + 0.01 } } }
for (name, g) in [("the usual window", wide), ("the smallest", least), ("a large one", full)] {
    let p = sheet(real, g), l = p.order.map { p.lines[$0]! }
    expect("\(name) holds the whole sheet", (g == least || p.height - Grid.foot <= g.height) && p.order.count == 14); expect("\(name): lines stack, deadlines stay on their lines", stacked(p) && inside(p) && apart(p))
    expect("\(name): titles keep to their column", l.filter { p.row($0.on)!.form != .island }.allSatisfy { $0.form == .folded ? $0.x >= g.title && $0.x + $0.width <= g.subject - Grid.gap + 3 : $0.x == g.title }); expect("\(name): five columns in order", [g.left, g.name, g.title, g.subject, g.due, g.right].allSatisfy { $0 == $0.rounded() } && g.left < g.name && g.name < g.title && g.title < g.subject && g.subject < g.due && g.due < g.right)
    expect("\(name): today is open, the rest is one line each", p.rows.filter { $0.form == .open }.map(\.id) == [.today] && p.rows.dropFirst().allSatisfy { $0.form == .island || $0.height == g.fold })
}
expect("the lines in order", first.rows.map(\.name) == ["Today", "Start early", "No day yet", "Next week", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"] && first.rows.map(\.number) == ["31", "", "", "", "4", "5", "6", "7", "8", "9"])
expect("a folded line says what it holds", first.row(jan4)!.rest == "and five more" && first.row(jan4)!.subject == "Health Assessment" && first.row(.day(day(2027, 1, 9)))!.due == "8:00 AM")
real.unfold(jan4); let four = sheet(real); expect("one line is open at a time", four.rows.filter { $0.form == .open }.map(\.id) == [jan4] && four.row(.today)!.rest == "Nothing is due today" && four.lines.values.filter { $0.on == jan4 && $0.form == .full }.count == 6 && stacked(four) && inside(four)); real.unfold(jan4); expect("the second click folds it", sheet(real) == first)
real.unfold(jan4); let spread = sheet(real), listed4 = spread.order.filter { spread.lines[$0]!.on == jan4 }, above = spread.lines[listed4[0]]!, k = listed4[1]; real.approach(k); let near = sheet(real); expect("opening a deadline moves nothing above it", near.lines[listed4[0]]! == above && near.lines[k]!.y == spread.lines[k]!.y && near.lines[k]!.form == .open && near.lines[listed4[2]]!.y - spread.lines[listed4[2]]!.y == near.row(jan6)!.y - spread.row(jan6)!.y); real.back(); expect("and it closes again", sheet(real) == spread)
expect("deadlines of a full day stand evenly", { let rows = listed4.map { spread.lines[$0]! }.filter { $0.rows == 1 && $0.cells.second }; return Set(rows.map(\.height)).count == 1 && rows[0].height >= Grid.base + Grid.step + Grid.closest }()); real.back()
func crowd(_ n: Int, _ step: Int) -> Store { let s = Store(today: t); s.items = (0..<n).map { i in var w = Work(title: i % 3 == 0 ? "A name so long that it has to take a second line somewhere on this sheet, whatever the size of the window is" : "Quiz \(i)", subject: "Ethics"); w.due = t.adding(1 + i * step); return w }; return s }
let busy = crowd(60, 2), many = sheet(busy); expect("a full semester has a line for every day", many.rows.count { if case .day = $0.id { true } else { false } } == 60 && many.order.count == 60 && stacked(many) && inside(many) && apart(many))
let row4 = first.row(jan4)!; expect("a height on the sheet is a line", first.row(at: row4.y + 9)?.id == jan4 && first.row(at: 5) == nil && first.row(at: 5000) == nil); expect("a point on it is a line or a deadline", first.stop(at: CGPoint(x: 600, y: row4.y + 9), wide) == .line(jan4) && spread.stop(at: CGPoint(x: 600, y: above.y + 9), wide) == .work(listed4[0]) && first.stop(at: CGPoint(x: 8, y: row4.y + 9), wide) == nil)

// The same work by subject
real.show(.home); for g in [wide, least, full] { let p = sheet(real, g); expect("eight subjects at \(Int(g.width))", p.rows.filter { if case .subject = $0.id { true } else { false } }.count == 8 && stacked(p) && inside(p) && apart(p)) }
let list = sheet(real); 
real.unfold(.semester(11)); let past = sheet(real); expect("a past semester opens in its place", past.row(.semester(12))!.rest == "14 to do" && past.row(.subject("MMW", 11))!.quiet && past.rows.filter { if case .subject(_, 11) = $0.id { true } else { false } }.count == 8); real.unfold(.subject("MMW", 11)); expect("and its subjects open in turn", real.semester == 11 && sheet(real).lines.values.filter { $0.form == .slim }.count == real.count(of: "MMW", in: 11)); real.back(); expect("Escape goes up one line at a time", real.unfolded == .semester(11)); real.back(); expect("to the semester she is in", real.unfolded == nil && real.page == .home && sheet(real) == list); real.back(); expect("and to the days", sheet(real) == first)
let lp = real.items.first { $0.title.hasPrefix("LP graph") }!; real.approach(lp.id); expect("past work opens under its subject", real.page == .home && real.unfolded == .subject(lp.subject, 11) && sheet(real).lines[lp.id]!.form == .open); real.show(.days)

// Carried to another line
func carry(_ s: Store, _ w: Work, _ p: Place?) { s.carrying = w.id; s.landing = p; s.land(s.work(w.id)!) }
let quiz = real.items.first { real.home($0) == .day(day(2027, 1, 8)) }!
carry(real, quiz, jan6); expect("a day takes a deadline", real.work(quiz.id)!.due == day(2027, 1, 6) && real.carrying == nil); carry(real, quiz, .span); expect("a line without a day does not", real.work(quiz.id)!.due == day(2027, 1, 6)); carry(real, quiz, .undated); expect("no day takes the date off", real.work(quiz.id)!.due == nil); carry(real, quiz, .today); expect("today starts it", real.work(quiz.id)!.status == "In Progress"); for _ in 0..<3 { real.undo() }; expect("each is one step to undo", sheet(real) == first)
carry(real, hand, jan4); expect("back on its own day it leaves Today", real.home(real.work(hand.id)!) == jan4 && real.work(hand.id)!.due == hand.due); real.undo(); carry(real, hand, .done); expect("what is done takes it too", real.work(hand.id)!.done); real.undo(); real.show(.home); carry(real, quiz, .subject("Pathfit", 12)); expect("a subject takes a deadline", real.work(quiz.id)!.subject == "Pathfit"); real.undo(); real.show(.days)
real.carrying = quiz.id; real.landing = jan6; says("it says what letting go does", real.promise, "Let go to move it to Wednesday, January 6"); real.landing = .span; says("and what it cannot do", real.promise, "This line cannot take it"); real.back(); expect("Escape puts it back", real.carrying == nil && real.landing == nil && real.items.count == 44)

// Typing: a new deadline, or one that is there
func typing(_ x: String) -> Typed { real.typed(x) }
expect("a date makes a deadline", typing("ethics quiz friday").ghosts.count == 1 && typing("ethics quiz friday").hits.isEmpty); expect("a word finds, and can still be written down", typing("quiz").hits.count > 4 && typing("quiz").hit != nil && typing("quiz").ghosts.first?.title == "Quiz"); expect("unknown words are new", typing("buy lab gown").ghosts.first?.title == "Buy gown"); expect("short names find", real.matches("funda").first?.subject == "Fundamentals of Nursing" && real.matches("soap gloves").count == 1 && real.matches("x").isEmpty)
real.draft = "quiz"; let hits = typing("quiz").hits.count; real.step(hits, in: []); expect("past the last match stands the new one", real.typed("quiz").hit == nil && real.typed("quiz").chosen == real.ghost && real.promise == "Return adds it without a date"); real.step(-1, in: []); expect("and back", real.typed("quiz").hit != nil); let lists = sheet(real); expect("what was found is listed in groups", lists.rows.map(\.name) == ["To do", "Finished", "New"] && stacked(lists) && inside(lists) && apart(lists)); real.clear()
real.draft = "Funda quiz Tuesday"; let mark = real.ghost, five = Place.day(day(2027, 1, 5)), before5 = sheet(real); expect("a typed deadline is named first on its day", before5.lines[mark]!.on == five && before5.lines[mark]!.x == wide.title && before5.row(five)!.taking && real.promise == "Return adds it to Tuesday, January 5"); real.submit(); expect("Return adds it there", real.work(mark)?.subject == "Fundamentals of Nursing" && sheet(real).lines[mark]!.on == five && real.draft.isEmpty && real.ghost != mark); real.undo()
real.draft = "Ethics exam Jan 11"; expect("a day without a line gets one while she types", sheet(real).rows.map(\.number) == ["31", "", "", "", "4", "5", "6", "7", "8", "9", "", "11"]); real.draft = "Ethics exam Jan 5"; expect("work to start early goes to its day", sheet(real).lines[real.ghost]!.on == five); real.clear()
real.wrote("Pcom report Jan 12\n\n Ethics exam Friday 8am \nbring gloves"); real.leaveOut(real.batch[0]); real.submit(); expect("one can be left out", real.items.count == 46 && real.batch.isEmpty); real.undo(); expect("they go together, and wait again", real.items.count == 44 && real.batch.count == 2)
real.draft = "Pcom quiz Jan 14"; expect("a line written meanwhile goes onto the list", real.promise == "Return puts it on the list" && sheet(real).lines[real.ghost]!.on == .new); real.submit(); expect("and waits with the others", real.batch.count == 3 && real.draft.isEmpty && real.items.count == 44 && real.batch[2].id != real.ghost)
let one = real.batch[1]; real.approach(one.id); expect("a new deadline opens where it stands", real.open == one.id && sheet(real).lines[one.id]!.form == .open && real.commands(one) == [.leave(keeps: false)] && real.promise == "Return closes it"); real.edit(one.id) { $0.type = "Retdem" }; real.jot("x"); real.back(); expect("and can be changed before it is added", real.work(one.id)!.type == "Retdem" && real.work(one.id)!.note.hasSuffix("x") && real.open == nil && real.items.count == 44)
real.unfold(jan4); expect("a day can be looked at meanwhile", sheet(real).row(jan4)!.form == .open && sheet(real).row(.today)!.form == .folded && stacked(sheet(real)) && inside(sheet(real))); real.unfold(.today); expect("today too", sheet(real).row(.today)!.form == .open); real.back(); expect("nothing but the list is open without a choice", sheet(real).rows.filter { $0.form == .open }.map(\.id) == [.new])
real.cursor = nil; real.back(); expect("Escape keeps the list", real.batch.count == 3); real.leaveAllOut(); expect("the whole list can be left out", real.batch.isEmpty && real.toast?.text == "Threw away three" && sheet(real) == first); real.undo(); expect("which can be undone", real.batch.count == 3); real.leaveAllOut(); real.toast = nil; real.wrote("one\n"); expect("one line is only typed", real.draft == "one"); real.clear()
// The keyboard walks the sheet, goes in and comes out
real.step(1, in: first.stops); real.step(1, in: first.stops); expect("arrows go from deadline to deadline", real.cursor == .work(real.now[0].id)); real.step(7, in: first.stops); expect("and on to the next line", real.cursor == .line(jan4)); real.enter(); expect("right goes in", real.unfolded == jan4 && real.chosen?.due == day(2027, 1, 4)); real.leave(); expect("left comes out", real.unfolded == nil && real.cursor == .line(jan4)); real.step(-9, in: first.stops); expect("above the first line she writes again", real.cursor == nil)

// Its words
func reason(_ w: Work, _ s: Store = real) -> String { s.reason(w).map(\.text).joined(separator: " ") }
says("why it is there", reason(hand), "Under Start early since December 30, 5 days before it is due"); let begunNow = real.now[1]; says("started", reason(begunNow), "Under Start early while it is in progress")
var bare = Work(title: "Bare", subject: ""); says("without a date", reason(bare), "Comes under Start early once it has a date or is in progress"); bare.due = t.adding(20); bare.type = "Exam"; bare.time = "8:00 AM"; says("far away", reason(bare), "Comes under Start early on January 13, 7 days before it is due"); bare.lead = 0; says("on the day", reason(bare), "Comes under Today on January 20, the day itself"); bare.due = t; says("today", reason(bare), "Under Today because it is due today"); bare.due = t.adding(-3); says("late", reason(bare), "Under Today because its date has passed"); bare.status = "Passed"; bare.doneOn = t; says("done", reason(bare), "Finished on Thursday, December 31")
expect("dates have one form in a column", [0, 1, 4, 13, 400].map { real.when(t.adding($0)) } == ["Today", "Tomorrow", "Mon, Jan 4", "Wed, Jan 13", "Feb 4, 2028"]); expect("and their own in a sentence", [0, 1, -3, 4, 13].map { real.longDay(t.adding($0)) } == ["today", "tomorrow", "December 28", "Monday", "January 13"])
func state(_ items: [Work]) -> String { let s = Store(today: t); s.items = items; return s.statement }
var over = a; over.status = "Passed"; over.doneOn = t; var later = a; later.id = UUID(); later.due = t.adding(9); var today1 = over; today1.due = t; expect("an empty day says so", state([]) == "Nothing is written down yet" && state([over]) == "Everything is done" && state([over, later]) == "Nothing is due today" && state([today1, later]) == "Nothing else is due today" && state([later]) == "Nothing is due today")
says("aloud", real.spoken(hand), "Handwashing & medical asepsis, Health Assessment RLE, Retdem, due Monday, high priority, bring own soap, gloves, and tissue (or paper towel)"); says("a folded line aloud", row4.spoken, "Monday, January 4. 6 deadlines: Handwashing & medical asepsis, Manual Interview Form (p. 11-15), Quiz, Signed acknowledgement form, Surprize quiz b4 meeting, Signed acknowledgement form")
real.approach(hand.id); let before = real.work(hand.id)!; for c in ["a", "n", "d"] { real.jot(c) }; expect("typing continues the note of an open deadline", real.work(hand.id)!.note == before.note + " and"); real.back(); real.undo(); expect("a note is one step to undo", real.work(hand.id) == before); real.approach(hand.id); real.beginNote(before); real.back(); real.back(); expect("an unchanged one is none", real.open == nil && sheet(real) == first)
real.approach(hand.id); real.move(hand.id, to: day(2027, 1, 20)); expect("a deadline that leaves its line closes", real.open == nil && sheet(real).lines[hand.id]!.on == .day(day(2027, 1, 20))); real.undo(); real.unfold(jan4); let six = real.items.filter { real.home($0) == jan4 }; for w in six { real.move(w.id, to: day(2027, 1, 6)) }; expect("a line that empties folds back to today", real.unfolded == nil && sheet(real).row(jan4) == nil); six.forEach { _ in real.undo() }; expect("VoiceOver reads the sheet from top to bottom", { let p = sheet(real); let all = p.rows.map { ($0.turn, $0.y) } + p.order.map { (p.lines[$0]!.turn, p.lines[$0]!.y) }; return zip(all.sorted { $0.0 < $1.0 }, all.sorted { $0.0 < $1.0 }.dropFirst()).allSatisfy { $0.1 <= $1.1 } }())

// Speaking. The microphone and the recognizer stand behind `Ears`, so this can be checked with neither.
final class Mouth: Ears {
    let sound = Sound(); var told: (Heard) -> Void = { _ in }, all = Heard(), shut = 0, no: Deaf?
    func open(fetching: @escaping (Double) -> Void, told: @escaping (Heard) -> Void, lost: @escaping () -> Void) async throws { if let no { throw no }; self.told = told }
    func close() async -> Heard { shut += 1; return all }
    func say(_ s: String, _ open: String = "") { all = Heard(said: words(s), saying: words(open)); told(all) }
}
func words(_ s: String) -> [Word] { s.split(separator: " ").map { Word(text: String($0), sure: 1) } }
func until(_ most: Double = 4, _ ok: () -> Bool) -> Bool { let end = Date.now + most; while !ok(), Date.now < end { RunLoop.main.run(until: .now + 0.02) }; return ok() }
func talking(_ list: [Work] = real.items) -> (Store, Mouth) { let s = Store(today: t), m = Mouth(); s.items = list; s.ears = m; s.beginTalk(); expect("the microphone opens", until { s.talk?.stage == .listening }); return (s, m) }
let (v, mouth) = talking(); let sheetful = v.items; expect("Return ends it", v.promise == "Return when you are done")
mouth.say("", "Ethics quiz"); expect("two readings have to agree on a new deadline, or a pause", v.batch.isEmpty && until { v.batch.count == 1 }); let first1 = v.batch[0].id
mouth.say("", "Ethics quiz on Friday. And an econ paper"); expect("one deadline stays the same while more is said about it", until { v.batch.count == 2 } && v.batch[0].id == first1 && v.batch[0].due == day(2027, 1, 1)); says("the words are there, as they were understood", v.talk?.words, "Ethics quiz on Friday. And an econ paper")
v.edit(first1) { $0.priority = "High" }; let left1 = v.batch[1]; v.leaveOut(left1)
mouth.say("Ethics quiz on Friday. And an econ paper on January 20.", "And a Pathfit report on Monday"); expect("what she changed or left out by hand stays that way", until { v.batch.count == 2 } && v.batch[0].priority == "High" && v.batch[1].subject == "Pathfit" && !v.batch.contains { $0.id == left1.id })
v.back(); _ = until { v.talk == nil }; v.submit(); expect("and Return adds them", v.items.count == sheetful.count + 2 && v.batch.isEmpty && v.toast?.text == "Added two: tomorrow, Monday"); v.undo(); expect("one step takes them back to the list", v.items == sheetful && v.batch.count == 2)
mouth.all = Heard(); v.beginTalk(); _ = until { v.talk?.stage == .listening }; mouth.say("Also a Pcom report on January 12. That's all."); expect("more can be said, and saying so ends it", until { v.talk == nil } && v.batch.count == 3 && mouth.shut == 2)

// Held against the sheet: the week she typed into it herself, said aloud
func said(_ s: String, _ list: [Work] = sheetful) -> Store { let v = Store(today: t); v.items = list; v.talk = Talk(); v.tally = Tally(); v.finish(Heard(said: words(s))); return v }
let whole = said(try String(contentsOfFile: "test/rambles.txt", encoding: .utf8).components(separatedBy: "\n").first!); says("nothing in her sheet is listed twice", whole.batch.map { "\($0.title), \($0.course)" }.joined(separator: "; "), ""); 
let moved = said("The Pcom quiz is moved to January 11."), pcom = sheetful.first { $0.subject == "Purposive Communication" && !$0.done }!
expect("and stands on the list, not on its day", sheet(moved).lines[pcom.id]!.on == .new && sheet(moved).lines[pcom.id]!.cells.state == "Was Jan 8"); moved.submit(); expect("adding it changes the sheet", moved.items.count == sheetful.count && moved.work(pcom.id)!.due == day(2027, 1, 11)); moved.undo(); expect("until it is undone", moved.items == sheetful)
let dated = said("The Funda RLE retdem is on January 20. I have an ethics quiz on January 14."), retdem = sheetful.first { $0.title == "Retdem" && !$0.done }!; expect("a day for one that had none", dated.batch.count == 2 && dated.batch[0].id == retdem.id && dated.batch[0].due == day(2027, 1, 20) && dated.batch[0].loose.isEmpty && sheet(dated).lines[retdem.id]!.cells.state == "Had no day"); dated.submit(); says("and named", dated.toast?.text, "Added one, changed one: January 14 and 20")
expect("two of a kind stay two", said("I have an ethics drug study on renal drugs due January 14.", [{ var w = Work(title: "Drug study on cardiac drugs", subject: "Ethics"); w.type = "Assignment"; w.due = day(2027, 1, 14); return w }()]).batch.map(\.title) == ["Drug study on renal drugs"]); expect("another day is another deadline", said("Pcom quiz on January 15.").batch.map(\.id).allSatisfy { i in !sheetful.contains { $0.id == i } }); expect("so is another quiz on the same day", said("I have a health assessment RLE quiz on Monday, and a health assessment RLE exam on Monday.").batch.map(\.type) == ["Exam"])
let noted = said("The micropara lab quiz next Saturday covers chapters 1 to 3."); expect("what is new about one is added to it", noted.batch.count == 1 && noted.batch[0].time == "8:00 AM" && noted.batch[0].note == "for chapters 1-3" && sheet(noted).lines[noted.batch[0].id]!.cells.state == "Note added" && sheet(noted).lines[noted.batch[0].id]!.cells.kind.contains("8:00 AM"))
let higher = said("The Pcom quiz is moved to January 11. I have an ethics quiz on January 14."); higher.show(.home); let stood = sheet(higher)
expect("the list stands above the subjects as well", stood.rows.first!.id == .new && stood.rows.contains { $0.id == .subject("Ethics", 12) } && stood.lines[pcom.id]!.on == .new && stood.order.count == Set(stood.order).count && stacked(stood) && inside(stood) && apart(stood)); higher.submit(); expect("and she stays where she was", higher.page == .home && higher.batch.isEmpty && sheet(higher).lines[pcom.id]!.on == .subject("Purposive Communication", 12))
let none = said("I am so tired today."); expect("words without a deadline stand on the line", none.draft == "I am so tired today." && none.batch.isEmpty && none.talk == nil); expect("silence says so", said("").toast?.text == "Nothing was heard"); let both = said("Ethics quiz on January 14. I'm so tired of all this reading."); 
let (typed1, mouth1) = talking([]); typed1.endTalk(); _ = until { typed1.talk == nil }; typed1.draft = "Funda quiz Tuesday"; typed1.beginTalk(); expect("a line written before goes onto the list first", typed1.batch.map(\.subject) == ["Fundamentals of Nursing"] && typed1.draft.isEmpty); _ = until { typed1.talk?.stage == .listening }; mouth1.say("The Funda quiz is at 8 am."); expect("and what she says about it belongs to it", until { typed1.batch.first?.time == "8:00 AM" } && typed1.batch.count == 1); typed1.endTalk(); _ = until { typed1.talk == nil }
let (reading1, mouth2) = talking([]); reading1.show(.home); reading1.beginTalk(); _ = until { reading1.talk?.stage == .listening }; expect("she can speak on any page", reading1.page == .home); reading1.endTalkWhenAway(); NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidSleepNotification, object: nil); expect("a dark screen closes the microphone", until { reading1.talk == nil } && mouth2.shut == 1)
let shy = Store(today: t), no = Mouth(); no.no = .refused; shy.ears = no; shy.beginTalk(); expect("without a microphone it says why", until { shy.deaf == .refused } && shy.talk == nil)

// Storage, backup, restore and starting again
let fm = FileManager.default, dir = fm.temporaryDirectory.appending(path: "nb-test-\(UUID().uuidString)"), file = dir.appending(path: "Work.json")
var p = Store(file: file); var q = Work(title: "Quiz \u{201C}one\u{201D}/2", subject: "Ethics"); q.due = day(2027, 1, 4); q.note = "line\nline"; q.lead = 6; p.add([q]); p.tick(q); p.lead["Exam"] = 9
p.batch = [Work(title: "Waits", subject: "")]; expect("a list waits through a restart", Store(file: file).batch == p.batch); p.batch = []; expect("and is gone once it is added", Store(file: file).batch.isEmpty)
let again = Store(file: file); expect("everything returns after a restart", again.items == p.items && again.items[0].doneOn == p.today && again.lead["Exam"] == 9 && again.today == cal.startOfDay(for: .now))
let copy = dir.appending(path: "copy.json"); try p.backup.write(to: copy); let had = p.items
p.remove(q); p.lead["Exam"] = 1; try p.restore(try Backup.read(copy)); expect("a backup brings back work and days in advance", p.items == had && p.lead["Exam"] == 9); p.undo(); expect("undo takes the restore back", p.items.isEmpty && p.lead["Exam"] == 1)
p.add([q]); p.lead["Exam"] = 4; p.undo(); expect("undoing an edit leaves days in advance alone", p.lead["Exam"] == 4); p.add([q]); p.reset(); expect("starting again returns to the import", p.items == Store.imported && p.lead["Exam"] == 4); p.undo(); expect("undo takes that back", p.items == [q])
func put(_ s: String) -> URL { let u = dir.appending(path: "\(UUID().uuidString).json"); try! s.write(to: u, atomically: true, encoding: .utf8); return u }
func trouble(_ s: String) -> Backup.Trouble? { do { _ = try Backup.read(put(s)); return nil } catch { return error as? Backup.Trouble } }
expect("other files are refused", trouble("hello") == .other && trouble("{}") == .other && trouble("{\"format\":4,\"items\":[{\"title\":\"x\",\"term\":12,\"due\":\"2027-02-31\"}]}") == .other && trouble("{\"format\":5}") == .newer)
let id = "7B0E1C5E-7C5B-4B0B-9A52-0D6E7C1B2A34", older = try Backup.read(put("{\"format\":4,\"keys\":{\"add\":{\"key\":\"n\",\"mods\":1048576}},\"pulled\":[\"\(id)\"],\"items\":[{\"id\":\"\(id)\",\"title\":\"x\",\"term\":12}],\"terms\":[{\"id\":12,\"subjects\":[{\"name\":\"Ethics\",\"short\":[],\"symbol\":\"scale.3d\",\"color\":3,\"parts\":true}]}]}"))
expect("a file from the version before still opens, started work in progress", older.fullItems[0].status == "In Progress" && older.fullTerms[0].subjects[0].name == "Ethics")
let damaged = dir.appending(path: "damaged/Work.json"); try fm.createDirectory(at: damaged.deletingLastPathComponent(), withIntermediateDirectories: true); try "{".write(to: damaged, atomically: true, encoding: .utf8)
let r2 = Store(file: damaged); r2.add([q]); let left = try fm.contentsOfDirectory(atPath: damaged.deletingLastPathComponent().path); expect("a damaged file is set aside, and saving goes on", r2.problem != nil && left.contains { $0.hasPrefix("Unreadable") } && Store(file: damaged).items == [q])
let sheet = try Backup.read(URL(fileURLWithPath: "test/work.json")); expect("the converted sheet reads as a backup", sheet.items.count == 44 && sheet.items.filter { $0.term == 12 && !$0.done }.count == 14)

// Files and links
let home = dir.appending(path: "files/Work.json"), out = dir.appending(path: "Quiz ñ 1.txt"), packed = dir.appending(path: "b.zip"); try "one".write(to: out, atomically: true, encoding: .utf8)
let f = Store(file: home); f.items = [q]; f.attach([out, URL(string: "https://example.com/a")!], to: q.id); let kept = f.items[0].files
try fm.removeItem(at: out); expect("a file is copied, so the original can go", kept.count == 2 && f.file(kept[0]) != nil && kept[1].name == "example.com/a"); expect("attachments return after a restart", Store(file: home).items == f.items)
f.attach([dir], to: q.id); expect("a folder is refused with the reason", f.notAdded?.contains("is a folder") == true && f.items[0].files == kept)
try f.backup.pack(to: packed, files: f.files); try f.backup.pack(to: packed, files: f.files)
let fresh = Store(file: dir.appending(path: "fresh/Work.json")); let b1 = try Backup.read(packed), gone = b1.missing; try fresh.restore(b1); b1.discard()
expect("a backup carries the files to another Mac", gone == 0 && fresh.items == f.items && fresh.file(kept[0]).flatMap { try? String(contentsOf: $0, encoding: .utf8) } == "one" && !fm.fileExists(atPath: b1.folder!.path))
try "two".write(to: f.file(kept[0])!, atomically: true, encoding: .utf8); try f.restore(try Backup.read(packed)); func text() -> String? { f.file(f.items[0].files[0]).flatMap { try? String(contentsOf: $0, encoding: .utf8) } }
let restored = text(); f.undo(); expect("restore brings the old version, undo the edited one", restored == "one" && text() == "two")
f.detach(kept[0], from: q.id); expect("removing can be undone", f.file(kept[0]) != nil); f.undo(); expect("the file is back", f.items[0].files == kept); f.detach(kept[0], from: q.id)
let kepts = Store(file: home); expect("an unused copy is cleared at the next start", kepts.file(kept[0]) == nil && kepts.items[0].files.count == 1)
let old = try Backup.read(put("{\"format\":4,\"items\":[{\"title\":\"x\",\"term\":12}]}")); try f.restore(old); expect("a plain file with only items restores", f.items.count == 1 && f.items[0].files.isEmpty)
expect("a name cannot lead out of the folder", ["../x", "..", "", "a/b"].allSatisfy { Attachment(name: $0).place(in: dir) == nil })
let junk = dir.appending(path: "junk.zip"); try Data([0x50, 0x4B, 3, 4, 9]).write(to: junk); expect("a broken zip is refused", { do { _ = try Backup.read(junk); return false } catch { return error as? Backup.Trouble == .other } }())
expect("web addresses", Attachment.web("moodle.feu.edu/x")?.scheme == "https" && Attachment.web(" https://a.b/c d") == nil && ["file:///etc/hosts", "javascript:alert(1)", "hello", "", "ftp://a.b"].allSatisfy { Attachment.web($0) == nil })

// Semesters
let g = Store(file: dir.appending(path: "terms/Work.json")); g.items = sheet.items; g.today = t; let open14 = g.opened.count
expect("the imported sheet is first year, every subject has a place", Set(sheet.items.map(\.term)) == [11, 12] && Term.complete(Term.standard, for: sheet.items) == Term.standard)
expect("the semester after", Term.after(11) == 12 && Term.after(12) == 21 && Term.after(13) == 21 && Term.after(21) == 22 && Term.name(31) == "3rd Year, 1st Semester" && Term.name(23) == "2nd Year, Summer"); expect("a semester is not started twice", g.begin(12, []) != nil)
expect("starting one hides nothing", g.begin(21, ["Maternal and Child Nursing", " Pharmacology ", "", "pharmacology"]) == nil && g.terms.last?.subjects.map(\.name) == ["Maternal and Child Nursing", "Pharmacology"] && g.opened.count == open14)
g.add([read("mcn quiz Jan 8", today: t, terms: g.terms).work]); expect("a name in use is refused, a new one moves its work", g.rename("Pharmacology", in: 21, to: "maternal and child nursing") != nil && g.rename("Maternal and Child Nursing", in: 21, to: "MCN 1") == nil && g.items.last?.subject == "MCN 1")
expect("semesters return after a restart", Store(file: dir.appending(path: "terms/Work.json")).terms == g.terms); g.undo(); expect("a rename is undone with its work", g.terms.last?.subjects[0].name == "Maternal and Child Nursing" && g.items.last?.subject == "Maternal and Child Nursing")
g.removeSubject("Maternal and Child Nursing", from: 21); g.end(21); expect("nothing that holds work can be removed", g.terms.last?.subjects.count == 2 && g.terms.count == 3); g.undo(); g.undo(); expect("starting a semester can be undone", g.terms.count == 2)
_ = g.begin(21, []); g.show(.home); g.unfold(.adding(21)); g.undo(); expect("a line that went away is not left open", g.unfolded == nil && g.semester == 12 && g.terms.count == 2); _ = g.begin(21, []); g.unfold(.semester(11)); g.end(21); expect("a semester without work can go again", g.terms.count == 2 && g.unfolded == nil && g.toast?.text == "Removed 2nd Year, 1st Semester"); g.show(.days)
expect("special characters in a name are plain text", g.addSubject("C++ (Lab) [1]", to: 12) == nil && read("c++ (lab) [1] quiz", today: t, terms: g.terms).work.type == "Test"); expect("a file with a broken semester is refused", trouble("{\"format\":4,\"items\":[{\"title\":\"x\",\"term\":99}]}") == .other && trouble("{\"format\":4,\"items\":[],\"terms\":[]}") == .other)

// The copy of a sheet that is laid out
let cells = Workbook.clean("<cols><col min=\"2\" max=\"2\" width=\"5.0\"/></cols><sheetData><row r=\"1\"><c r=\"B1\" s=\"1\" t=\"b\"><v>1</v></c><c r=\"C1\" t=\"b\"><v>1</v></c></row><row r=\"2\"><c r=\"C2\"><v>5</v></c></row><row r=\"3\"><c r=\"B3\" t=\"b\"><v>0</v></c></row><row r=\"4\"/></sheetData>")
expect("narrow TRUE is a tick, wide stays, ready rows go", cells.contains("<c r=\"B1\" s=\"1\" t=\"inlineStr\"><is><t>\u{2611}</t>") && cells.contains("<c r=\"C1\" t=\"b\"><v>1</v>") && cells.contains("r=\"2\"") && !cells.contains("r=\"3\"") && cells.hasSuffix("</sheetData>"))
checkReference(); checkOrders(); checkList(); checkFront(); checkDays(); checkCalendar(); checkHome(); checkWording(); checkDaily(); checkAccuracy(); checkState(); checkPhonetics(); checkData(); checkSpeech(); checkPlanCache(); checkBuildOffice(); checkNames(); checkMenuBar()
try? fm.removeItem(at: dir)
print(bad == 0 ? "\(ran) checks passed" : "\(bad) of \(ran) failed")

if bad != 0 { exit(1) }
