import Foundation

func checkList() {
    func work(_ title: String, _ subject: String = "Ethics", _ due: Date? = nil, _ type: String = "") -> Work { var w = Work(title: title, subject: subject); w.due = due; w.type = type; return w }
    // The same work in another reading has another id
    func anew(_ w: Work, _ body: (inout Work) -> Void = { _ in }) -> Work { var x = w; x.id = UUID(); body(&x); return x }

    // Orders
    let quiz = work("Quiz", "Ethics", t.adding(6), "Test"), paper = work("Paper on triage", "Pathfit", t.adding(9), "Assignment")
    let (o, _) = talking([quiz, paper]); var r = Ramble(); let bath = work("Bed bath", "Ethics", t.adding(8), "Retdem")
    r.works = [bath]; o.take(r); expect("an ordinary sentence waits for a second reading", o.batch.isEmpty)
    var later = quiz; later.due = t.adding(12); r = Ramble(); r.works = [anew(bath)]; r.changed = [later]; r.now = quiz.id; r.told = "Quiz moved"; r.orders = 1; o.take(r)
    expect("an order shows at once", o.batch.first { $0.id == quiz.id }?.due == t.adding(12) && o.spoken == quiz.id && o.understoodLast == "Quiz moved" && o.items == [quiz, paper])
    let made = anew(bath); r.works = [made]; r.now = made.id; r.asks = "Which quiz?"; o.take(r); expect("what is spoken of keeps its identity on the list", o.batch.count == 2 && o.spoken == o.batch.first { $0.title == "Bed bath" }?.id && o.spoken != made.id && o.question == "Which quiz?")
    r.orders = 2; r.erased = [paper.id]; r.asks = ""; o.take(r); expect("an erased planner item waits", o.isNew(paper.id) && o.erased == [paper.id] && o.items.contains(paper))
    o.finish(r); let news = o.batch.first { $0.title == "Bed bath" }!.id; o.addAll(); expect("and goes when the list is added", !o.items.contains { $0.id == paper.id } && o.items.count == 2 && o.justAdded == [news]); says("each is counted", o.toast?.text, "Added one, changed one, deleted one: January 8 and 12")
    o.undo(); expect("and is back after Undo", o.items == [quiz, paper] && o.isNew(paper.id) && o.erased.contains(paper.id)); o.leaveOut(paper); says("leaving it out keeps it", o.toast?.text, "Kept \u{201C}Paper on triage\u{201D} as it was"); expect("in the planner", o.items.contains(paper) && !o.isNew(paper.id))

    // What waited before she spoke
    let w = Store(today: t); w.items = [quiz]; w.batch = [bath, later]; w.talk = Talk(); w.tally = Tally(w.batch); r = Ramble(); r.orders = 1; r.erased = [bath.id]; w.take(r); expect("an erased one that waited leaves the list", w.batch == [later] && w.erased.isEmpty)
    r.erased = [bath.id, quiz.id]; r.orders = 2; w.take(r); expect("one that waited to be changed is deleted instead", w.batch == [later] && w.erased == [quiz.id]); r.erased = []; var back = later; back.due = t.adding(20); r.changed = [back]; r.orders = 3; w.take(r); expect("until another order changes it", w.batch == [bath, back] && w.erased.isEmpty)
    let (adds, mouth) = talking([]); r = Ramble(); r.works = [bath]; r.adds = true; r.words = "x"; adds.take(r); expect("adding everything closes the microphone", until { adds.talk == nil } && mouth.shut == 1); adds.talk = Talk(); adds.tally = Tally(); adds.finish(r); expect("and then adds", adds.batch.isEmpty && adds.items.map(\.title) == ["Bed bath"] && adds.talk == nil)

    // Her hand
    let h = Store(today: t); h.items = []; h.talk = Talk(); h.tally = Tally(); r = Ramble(); r.works = [bath]; h.take(r, last: true); let id = h.batch[0].id
    h.edit(id) { $0.priority = "High" }; h.note(id, "bring soap"); r.works = [anew(bath) { $0.time = "8:00 AM"; $0.note = "with a towel" }]; h.take(r, last: true)
    expect("a hand edit survives a later sentence about another fact", h.batch.count == 1 && h.batch[0].priority == "High" && h.batch[0].note == "bring soap" && h.batch[0].time == "8:00 AM")
    h.edit(id) { $0.due = t.adding(10) }; r.works = [anew(bath) { $0.time = "8:00 AM" }]; h.take(r, last: true); expect("a day set by hand stays", h.batch[0].due == t.adding(10)); r.works = [anew(bath) { $0.due = t.adding(11) }]; h.take(r, last: true); expect("until she says another one", h.batch[0].due == t.adding(11) && h.batch[0].priority == "High")

    // Orders wait for the end of a sentence, and a pause ends it
    let (p, m) = talking([]); m.say("", "Ethics quiz on Friday"); expect("a pause reads the open words as finished", until { p.tally.still && !p.tally.reading && p.batch.count == 1 }); m.say("", "Ethics quiz on Friday at 8 am"); expect("and speaking on opens them again", !p.tally.still); p.endTalk(); _ = until { p.talk == nil }

    // Wording
    let several = Store(today: t); several.batch = [quiz, paper, bath]; several.leaveOut(quiz); says("one with its name", several.toast?.text, "Threw away \u{201C}Quiz\u{201D}"); several.leaveAllOut(); says("the button throws the whole list away, with the number", several.toast?.text, "Threw away two"); expect("the list is empty then", several.batch.isEmpty); several.undo(); expect("and comes back", several.batch.count == 2)
    let whole = said("The Pcom quiz is on Friday January 8."); expect("what is in the planner is named", whole.batch.isEmpty && whole.toast?.text.hasPrefix("Already in your planner: ") == true && whole.draft.isEmpty)
    let both = said("Ethics quiz on January 14. I'm so tired of all this reading."); expect("what gave nothing is named under the list", both.aside.left == ["I'm so tired of all this reading"] && sheet(both).rows.first!.more == ["Not used: \u{201C}I'm so tired of all this reading\u{201D}"])

    // Learning
    typealias L = Vocabulary.Lesson; func learned(_ a: String, _ b: String) -> [String] { Vocabulary.lessons(from: work(a), to: work(b), Term.standard).map { "\($0.heard) > \($0.meant)" } }
    says("two words at a time", learned("Vitamin signs", "Vital signs").joined(), "vitamin signs > vital signs"); says("in the middle", learned("Read about vitamin signs today", "Read about vital signs today").joined(), "vitamin signs > vital signs"); says("a word cut in two", learned("Test on hand washin", "Test on handwashing").joined(), "hand washin > handwashing")
    expect("a changed mind is no lesson", [("Quiz on triage", "Exam on triage"), ("Vitamin signs", "Reading list"), ("Surgical asepsis", "Medical asepsis"), ("Chapter 3", "Chapter 4"), ("Vital signs", "Vital signs practice"), ("vital signs", "Vital signs"), ("Ethics paper", "Ethnic paper"), ("Report Monday", "Report Sunday")].allSatisfy { learned($0, $1).isEmpty })
    let one = L(heard: "vitamin signs", meant: "vital signs"); expect("the same word replaces its older pair", Vocabulary.learn([L(heard: "Vitamin signs", meant: "vitals")], into: [one]).all.map(\.meant) == ["vitals"]); expect("turned around, it is gone", Vocabulary.learn([L(heard: "vital signs", meant: "vitamin signs")], into: [one]).all.isEmpty)
    // Letters only, because numbers are no part of a word
    func name(_ n: Int) -> String { String(n).map { String(UnicodeScalar(UInt8(97 + $0.wholeNumberValue!))) }.joined() }
    let many = Vocabulary.learn((0...200).map { L(heard: "vitamin sign\(name($0))", meant: "vital signs\(name($0))") }, into: []).all; expect("201 lessons become 200, the oldest goes", many.count == 200 && many[0].heard == "vitamin signb")
    let file = dir.appending(path: "lessons/Work.json"), k = Store(file: file); k.items = []; func size() -> Int { (try? Data(contentsOf: file).count) ?? 0 }; let bare = size()
    k.lessons = many; k.save(); expect("200 lessons are small", size() - bare < 20_000); expect("lessons survive a restart", Store(file: file).lessons == many)

    k.lessons = []; k.talk = Talk(); k.tally = Tally(); r = Ramble(); r.words = "x"; r.works = [work("Vitamin signs", "Ethics", t.adding(6))]; r.lessons = [L(heard: "triads", meant: "triage")]; k.take(r); expect("nothing is learned while she talks", k.lessons.isEmpty)
    k.finish(r); says("a lesson is said", k.toast?.text, "From now on, triads is heard as triage"); expect("and offers Undo", k.toast?.undo == true && k.lessons.count == 1)
    k.undo(); expect("Undo forgets it", k.lessons.isEmpty && k.batch.count == 1); k.finish(r)
    k.edit(k.batch[0].id) { $0.title = "Vital signs" }; k.addAll(); expect("a title corrected by hand is a lesson", k.lessons.last == one); says("said with what was added", k.toast?.text.components(separatedBy: ". ").last, "From now on, vitamin signs is heard as vital signs")
    says("and heard from then on", Vocabulary(Term.standard, [], Store(file: file).lessons).read(words("a quiz on vitamin signs.")), "a quiz on vital signs.")
    // Corrected on the list, then the microphone opens again
    k.items = []; k.lessons = []; k.ears = Mouth(); r.lessons = []; k.talk = Talk(); k.tally = Tally(); k.finish(r); k.edit(k.batch[0].id) { $0.title = "Vital signs" }; k.beginTalk(); _ = until { k.talk?.stage == .listening }; k.endTalk(); _ = until { k.talk == nil }; k.addAll(); expect("a correction outlives another talk", k.lessons == [one])

    // Saving
    let busy = dir.appending(path: "gathers/Work.json"), g = Store(file: busy); g.gathers = true; var n = Saving.writes; for i in 0..<10 { g.items = [work("Quiz \(i)")] }
    expect("quick changes are collected", Saving.writes == n && !fm.fileExists(atPath: busy.path)); RunLoop.main.run(until: .now + 0.6); g.flush(); expect("ten give one write, of the last", Saving.writes == n + 1 && Store(file: busy).items == g.items)
    n = Saving.writes; g.items = [work("Last")]; g.flush(); expect("flush leaves nothing behind", Saving.writes == n + 1 && Store(file: busy).items == g.items); RunLoop.main.run(until: .now + 0.5); expect("and nothing is written twice", Saving.writes == n + 1)
    let wall = dir.appending(path: "wall"); try? "x".write(to: wall, atomically: true, encoding: .utf8); let stuck = Store(file: wall.appending(path: "Work.json")); stuck.gathers = true; stuck.items = []; expect("a failed write says so", until { stuck.problem != nil })
    let e = Store(file: dir.appending(path: "erased/Work.json")); e.items = [quiz]; e.talk = Talk(); e.tally = Tally(); r = Ramble(); r.erased = [quiz.id]; r.orders = 1; e.take(r); expect("what is to be deleted waits through a restart", Store(file: e.file).erased == [quiz.id]); e.addAll(); expect("and is forgotten with it", Store(file: e.file).erased.isEmpty && Store(file: e.file).items.isEmpty)

    // Everything from here on goes through her words, as the app does it
    func dated(_ x: String, _ subject: String, _ type: String, _ n: Int) -> Work { var w = Work(title: x, subject: subject); w.type = type; w.due = day(2027, 1, n); return w }
    // Told twice, because an ordinary deadline waits for a second reading
    func heard(_ s: Store, _ x: String) { for sure in [0.99, 1] { let h = Heard(said: x.split(separator: " ").map { Word(text: String($0), sure: sure) }); (s.ears as! Mouth).all = h; s.hear(h); _ = until { !s.tally.reading && !s.tally.unread && s.tally.taken.heard == h } } }
    func open(_ s: Store) { s.beginTalk(); _ = until { s.talk?.stage == .listening } }
    func shut(_ s: Store) { s.endTalk(); _ = until { s.talk == nil } }
    func store(_ items: [Work], _ x: String = "") -> Store { let s = Store(today: t); s.items = items; s.ears = Mouth(); if !x.isEmpty { open(s); heard(s, x) }; return s }
    let exam = dated("Exam", "Ethics", "Exam", 15), pcom = dated("Quiz", "Purposive Communication", "Test", 8)

    // Undo under the list
    var u = store([exam], "Pathfit quiz on January 12. Move the Ethics exam to January 18."); u.items.append(pcom); u.remove(pcom); let kept = u.items
    expect("an order can be undone while she speaks", u.batch.count == 2 && u.undoSaid() && u.batch.map(\.subject) == ["Pathfit"] && u.items == kept); says("and the text says so", u.understoodLast, "Went one step back")
    heard(u, "Pathfit quiz on January 12. Move the Ethics exam to January 18. Also a Funda quiz on January 13."); expect("it stays undone when she goes on", Set(u.batch.map(\.subject)) == ["Pathfit", "Fundamentals of Nursing"] && !u.batch.contains { $0.id == exam.id }); expect("the pressed Undo is none of her words", u.talk?.words.contains("Undo") == false)
    expect("no order is left to undo", !u.undoSaid()); shut(u); expect("nor once she has stopped", u.batch.count == 2 && !u.undoSaid())
    u = store([exam, pcom], "Move the Ethics exam to January 18. Delete the Pcom quiz."); shut(u); expect("both wait", u.batch.count == 2 && u.erased == [pcom.id]); expect("after she has stopped the last one goes first", u.undoSaid() && u.erased.isEmpty && u.batch.map(\.id) == [exam.id]); expect("then the one before", u.undoSaid() && u.batch.isEmpty && u.items.count == 2)
    u = store([exam], "Ethics exam moved."); u.leaveAllOut(); shut(u); expect("a list without orders has none", !u.undoSaid())
    u = store([], "Pathfit quiz on January 12. Move it to January 14."); shut(u); u.edit(u.batch[0].id) { $0.priority = "High" }; expect("undo keeps what she did by hand", u.undoSaid() && u.batch[0].due == day(2027, 1, 12) && u.batch[0].priority == "High"); u.addAll(); expect("an added list has nothing said to undo", !u.undoSaid())

    // A second talk about the same list
    u = store([exam], "Move the Ethics exam to January 18."); shut(u); open(u); heard(u, "Delete everything."); shut(u); expect("emptying the list leaves the planner alone", u.batch.isEmpty && u.erased.isEmpty && u.items == [exam])
    u = store([exam], "Delete the Ethics exam."); shut(u); expect("marked", u.erased == [exam.id]); open(u); heard(u, "Also a Pathfit quiz on January 12."); expect("another deadline leaves the mark", u.erased == [exam.id] && u.batch.count == 2); shut(u); open(u); heard(u, "Bring back the Ethics exam."); expect("brought back in a later talk", u.erased.isEmpty && u.batch.map(\.subject) == ["Pathfit"])
    u = store([exam], "Delete the Ethics exam."); shut(u); open(u); heard(u, "Delete everything."); shut(u); expect("emptying the list takes the mark off", u.erased.isEmpty && u.batch.isEmpty && u.items == [exam])
    u = store([exam], "Delete the Ethics exam."); shut(u); open(u); heard(u, "Move the Ethics exam to January 19."); shut(u); expect("moving it does too", u.erased.isEmpty && u.batch.first?.due == day(2027, 1, 19) && u.batch.first?.doneOn == nil)

    // Her hand, then an order
    let was = "Pathfit quiz on January 12. "; u = store([], was); u.edit(u.batch[0].id) { $0.due = day(2027, 1, 15); $0.priority = "High" }; heard(u, was + "Move the Pathfit quiz to January 12."); expect("a later order wins with the day first heard", u.batch.count == 1 && u.batch[0].due == day(2027, 1, 12) && u.batch[0].priority == "High")
    heard(u, was + "Move the Pathfit quiz to January 12. Make the Pathfit quiz medium priority."); expect("the priority too", u.batch[0].priority == "Medium"); expect("which can be undone", u.undoSaid() && u.batch[0].priority == "High" && u.batch[0].due == day(2027, 1, 12))
    u = store([pcom], "Move the Pcom quiz to January 12."); u.edit(pcom.id) { $0.due = day(2027, 1, 15) }; heard(u, "Move the Pcom quiz to January 12. Move the Pcom quiz to January 12."); expect("in the planner as well", u.batch.first?.due == day(2027, 1, 12)); u.edit(pcom.id) { $0.due = day(2027, 1, 15) }; shut(u); expect("and the last word is hers", u.batch.first?.due == day(2027, 1, 15))
    for who in ["the Pathfit quiz", "it"] { u = store([], was); u.note(u.batch[0].id, "bring soap"); heard(u, was + "Add to \(who): bring a ruler."); says("a note keeps both, \(who)", u.batch.first?.note, "bring soap; bring a ruler") }
    let two = "Ethics paper on January 12. Pathfit quiz on January 13. "; u = store([], two); u.edit(u.batch[0].id) { $0.title = "Essay on triage" }; heard(u, two + "Delete the triage essay."); expect("an order finds the name she gave", u.batch.map(\.subject) == ["Pathfit"])
    u = store([], two); u.leaveOut(u.batch[0]); heard(u, two + "Delete the first one."); expect("what she threw away does not count", u.batch.isEmpty); shut(u); expect("and stays away", u.batch.isEmpty && u.draft.isEmpty)
    u = store([], two); u.edit(u.batch[0].id) { $0.priority = "High" }; heard(u, two + "Make it low priority."); expect("it is still the last one she spoke of", u.batch.map(\.priority) == ["High", "Low"])
    let mark = Mark(words("we have a pee com quiz on Friday."), 8); expect("a place is found again after a correction", mark.place(in: words("we have a Pcom quiz on Friday. Delete it.")) == 7 && mark.place(in: words("we have a")) == 3)

    // Without a list
    let twice = [pcom, dated("Quiz", "Purposive Communication", "Test", 12)]
    u = store(twice, "Delete the Pcom quiz."); shut(u); expect("a question stays after she stops", u.question.hasPrefix("Which quiz?") && u.toast?.text == u.question && u.draft.isEmpty)
    u = store([exam], "Delete the Pathfit retdem."); shut(u); expect("so does an answer", u.toast?.text.hasPrefix("Nothing here fits") == true && u.draft.isEmpty && u.items == [exam]); u = store([exam], "Delete the Pathfit retdem. I am so tired today."); shut(u); expect("an order never stands on the line: \(u.draft)", !u.draft.contains("elete"))

    // The microphone is open, and does not hear yet
    let slow = Store(today: t), late = Late(); slow.ears = late; slow.beginTalk(); expect("it gets ready first", until { late.opened } && slow.isWarming); RunLoop.main.run(until: .now + 0.1); expect("until there is sound", slow.isWarming); late.sound.add([0.1, 0.2]); expect("then it listens", until(1) { slow.talk?.stage == .listening } && !slow.isWarming); shut(slow)

    // A failed write, and the files of what waits
    let lock = dir.appending(path: "locked"); try! fm.createDirectory(at: lock, withIntermediateDirectories: true); let z = Store(file: lock.appending(path: "Work.json")); z.gathers = true; z.items = [quiz]; z.flush()
    try! fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: lock.path); z.items = [paper]; expect("the write fails", until { z.problem != nil }); try! fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: lock.path); z.flush(); expect("closing makes up for it", Store(file: z.file).items == [paper] && z.problem == nil)
    let sheetOut = dir.appending(path: "waits.txt"), zip = dir.appending(path: "waits.zip"); try! "one".write(to: sheetOut, atomically: true, encoding: .utf8); let full = Store(file: dir.appending(path: "waits/Work.json")); full.items = []; full.batch = [quiz]; full.attach([sheetOut], to: quiz.id)
    try! full.backup.pack(to: zip, files: full.files); var carried = try! Backup.read(zip); expect("a backup carries the files of what waits", carried.missing == 0 && carried.waiting![0].files[0].file(in: carried.folder!.appending(path: "Files")) != nil); carried.discard(); carried.folder = lock; expect("and misses them when they are gone", carried.missing == 1)

    u = store([]); u.items = [exam]; u.batch = [later]; u.items.append(quiz); u.leaveOut(later); says("a change left out keeps the old one", u.toast?.text, "Kept \u{201C}Quiz\u{201D} as it was")
    expect("words that are all right are no lessons", [("Hypertension report", "Hypotension report"), ("Infection control", "Injection control"), ("Bring black pen", "Bring blue pen"), ("Ten items", "Two items")].allSatisfy { Vocabulary.learn(Vocabulary.lessons(from: work($0), to: work($1), Term.standard) + [L(heard: $0.lowercased(), meant: $1.lowercased())], into: []).all.isEmpty })

    // Undo has an end, and it is silent
    u = store([exam, pcom], "Move the Ethics exam to January 18. Delete the Pcom quiz."); expect("there is an order to undo", u.canUndoSaid); _ = u.undoSaid(); expect("and one more", u.canUndoSaid); _ = u.undoSaid(); let says1 = u.understoodLast; expect("then none, without a word", !u.canUndoSaid && !u.undoSaid() && u.understoodLast == says1); shut(u)
    u = store([], was); u.edit(u.batch[0].id) { $0.priority = "High" }; heard(u, was + "Move the Pathfit quiz to January 14."); expect("the same on a list changed by hand", u.undoSaid() && !u.canUndoSaid && !u.undoSaid() && u.batch[0].priority == "High" && u.batch[0].due == day(2027, 1, 12)); shut(u)
    u = store([exam], "Move the Ethics exam to January 18. Undo that."); expect("a spoken undo leaves nothing to press", !u.canUndoSaid); shut(u)
    let long = (0..<30).map { "Pathfit quiz on chapter \($0) is on January \(10 + $0 % 20)." }.joined(separator: " "); u = store([exam], "\(long) Delete the Ethics exam. \(long)"); let clock = Date.now; expect("a long talk is undone", u.undoSaid() && u.erased.isEmpty); let took = Date.now.timeIntervalSince(clock), one1 = Date.now; _ = ramble("\(long) Delete the Ethics exam. \(long)", today: t, planner: [exam]); expect("in the time of a few readings", took < 4 * Date.now.timeIntervalSince(one1) + 0.1); shut(u)

    // On, off and on again while the Mac gets ready
    let again = Store(today: t), lazy = Lazy(); again.ears = lazy; again.beginTalk(); _ = until { lazy.opens == 1 }; again.endTalk(); again.beginTalk(); expect("the second start waits for the first", until { again.talk?.stage == .listening }); RunLoop.main.run(until: .now + 0.4); expect("and is the one that listens", lazy.opens == 2 && lazy.closed == 1 && lazy.live && again.talk?.stage == .listening); shut(again)

    u = store([exam] + twice, "Move the Ethics exam one week later and delete the Pcom quiz."); shut(u); open(u); heard(u, "The one on January 12."); shut(u)
    expect("answers repeat only the unresolved order", u.batch.first { $0.id == exam.id }?.due == day(2027, 1, 22) && u.erased == [twice[1].id])
    u = store([exam] + twice, "Delete the Ethics exam. Mark the Pcom quiz as done."); shut(u); open(u); heard(u, "The one on January 12."); shut(u)
    expect("answer the mark question", u.batch.first { $0.id == twice[1].id }?.done == true && u.erased == [exam.id])
    u = store([exam], "Pathfit quiz on January 12."); shut(u); _ = u.rename("Pathfit", in: 12, to: "Wellness"); open(u)
    heard(u, "The Wellness quiz is at 8 am."); u.undo(); heard(u, "The Wellness quiz is at 8 am. Ethics paper on January 13."); shut(u)
    expect("undo a rename during the next talk: \(u.batch.map { $0.subject + $0.time })", u.batch.count == 2 && u.batch.contains { $0.subject == "Pathfit" && $0.time == "8:00 AM" })
    // A question answered in the next talk
    u = store(twice, "Delete the Pcom quiz."); shut(u); open(u); expect("the question is still there", u.question.hasPrefix("Which quiz?")); heard(u, "The one on January 12."); expect("the next talk answers it", u.erased == [twice[1].id] && u.question.isEmpty); expect("with only her new words", u.talk?.words.contains("Pcom") == false); shut(u); expect("nothing of it on the line", u.draft.isEmpty && u.batch.count == 1)
    u = store(twice, "Delete the Pcom quiz."); shut(u); open(u); heard(u, "The one on January 25."); shut(u); expect("an answer that fits none stays off the line", u.draft.isEmpty && u.erased.isEmpty)
    u = store(twice, "Delete the Pcom quiz."); shut(u); open(u); heard(u, "Ethics exam on January 15."); shut(u); expect("another deadline lets the question go", u.batch.map(\.subject) == ["Ethics"] && u.question.isEmpty && u.erased.isEmpty)
    u = store(twice, "Delete the Pcom quiz."); shut(u); u.say("Something else"); open(u); heard(u, "The one on January 12."); expect("a question no longer on show is over", u.erased.isEmpty); shut(u)

    // A subject that gets another name while she speaks
    u = store([], "Pathfit quiz on January 12."); let names = u.terms; func call(_ n: String) { _ = u.rename("Pathfit", in: 12, to: n); if u.renamed.isEmpty { u.renamed = [.init(from: "Pathfit", to: n, term: 12)] } }
    call("Wellness"); heard(u, "Pathfit quiz on January 12. Pathfit exam on January 13. Wellness retdem on January 14."); expect("the new name stays, and both are understood: \(u.batch.map(\.subject))", u.batch.count == 3 && u.batch.allSatisfy { $0.subject == "Wellness" && $0.term == 12 })
    u.renamed = []; u.terms = names; for w in u.batch { u.edit(w.id) { $0.subject = "Pathfit" } }; heard(u, "Pathfit quiz on January 12. Pathfit exam on January 13. Pathfit retdem on January 14. Pathfit report on January 15."); expect("taken back, the old one stays: \(u.batch.map(\.subject))", u.batch.count == 4 && u.batch.allSatisfy { $0.subject == "Pathfit" }); shut(u)
    u.renamed = [.init(from: "a", to: "b", term: 12)]; open(u); expect("a new talk begins without old names", u.renamed.isEmpty); shut(u)

    // What is to be deleted, in a second talk
    for x in ["Keep the Ethics exam.", "Don't delete the Ethics exam."] { u = store([exam], "Delete the Ethics exam."); shut(u); open(u); heard(u, x); shut(u); expect("unmarked, not added: \(x)", u.erased.isEmpty && u.batch.isEmpty && u.items == [exam] && u.draft.isEmpty) }
    u = store([exam], "Delete the Ethics exam."); shut(u); open(u); heard(u, "Bring back the Ethics exam. Undo that."); expect("brought back and undone, it is to be deleted again", u.erased == [exam.id] && u.batch.map(\.id) == [exam.id]); shut(u)

    // "Funda" in other words
    func read(_ x: [(String, Double)]) -> String { Vocabulary(Term.standard).read(x.map { Word(text: $0.0, sure: $0.1) }) }
    says("an unsure phrase before a quiz", read([("Tuesday,", 0.8), ("phone", 0.1), ("the", 0.8), ("quiz,", 0.7)]), "Tuesday, Funda quiz,"); says("the same with for", read([("busy", 0.9), ("for", 0.3), ("the", 0.3), ("quiz", 0.9), ("on", 0.5)]), "busy Funda quiz on")
    says("said surely it stays", read([("busy", 0.9), ("for", 0.95), ("the", 0.95), ("quiz", 0.9)]), "busy for the quiz"); says("and where it makes sense", read([("study", 0.9), ("for", 0.3), ("the", 0.3), ("quiz", 0.9)]), "study for the quiz")
}
private final class Late: Ears {
    let sound = Sound(); var opened = false
    func open(fetching: @escaping (Double) -> Void, told: @escaping (Heard) -> Void, lost: @escaping () -> Void) async throws { opened = true }
    func close() async -> Heard { Heard() }
}
private final class Lazy: Ears {
    let sound = Sound(); var opens = 0, closed = 0, live = false
    func open(fetching: @escaping (Double) -> Void, told: @escaping (Heard) -> Void, lost: @escaping () -> Void) async throws { opens += 1; try? await Task.sleep(for: .seconds(0.3)); live = true }
    func close() async -> Heard { closed += 1; live = false; return Heard() }
}
