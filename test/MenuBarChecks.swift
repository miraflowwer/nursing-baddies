import Foundation

func checkMenuBar() {
    let now = day(2027, 1, 2)
    func work(_ title: String, _ due: Date?, _ status: String = "Not Started", priority: String = "Medium", time: String = "") -> Work {
        var w = Work(title: title, subject: "Fundamentals of Nursing"); w.due = due; w.status = status; w.priority = priority; w.time = time; return w
    }
    func store(_ items: [Work]) -> Store { let s = Store(today: now); s.items = items; return s }
    func many(_ n: Int, _ due: Date?, _ status: String = "Not Started") -> [Work] { (0..<n).map { work("Work \($0)", due, status) } }
    func shape(_ s: Store) -> String {
        Glance(s).parts.map { p in "\(s.heading(p.name)) \(p.works.count)" + (p.hidden > 0 ? "+\(p.hidden)" : "") }.joined(separator: " | ")
    }
    let yesterday = now.adding(-1), monday = now.adding(2), wednesday = now.adding(4)

    // Order, headings and what each row says
    let s = store([work("Quiz", monday, priority: "Very High", time: "9:00 AM"), work("Form", yesterday), work("Report", now), work("Essay", wednesday), work("Diary", nil, "In Progress"), work("Someday", nil)]), g = Glance(s)
    says("menu bar: late, today, the days, started work", shape(s), "Late 1 | Today 1 | Monday, January 4 1 | Wednesday, January 6 1 | Also in progress 1")
    expect("menu bar: the number is late and today, the rest is counted", g.due == 2 && g.rest == 1)
    says("menu bar: a row leaves its date to the heading", s.aside(s.items[0], in: .day(monday)), "Funda, 9:00 AM")
    says("menu bar: late work says its date", s.aside(s.items[1], in: .late), "Funda, Jan 1")
    says("menu bar: started work without a date", s.aside(s.items[4], in: .begun), "Funda, No date")
    expect("menu bar: how far away a day is", s.distance(.day(monday)) == "in two days" && s.distance(.day(now.adding(1))) == "tomorrow")
    expect("menu bar: the bow is read aloud with its number", s.counted(2) == "Nursing Baddies, two due" && s.counted(0) == "Nursing Baddies")

    // Limits
    says("menu bar: a day that does not fit is cut", shape(store(many(5, monday) + many(6, wednesday))), "Monday, January 4 5 | Wednesday, January 6 3+3")
    says("menu bar: never \"and one more\"", shape(store(many(9, monday))), "Monday, January 4 9")
    says("menu bar: today keeps its place beside a lot of late work", shape(store(many(20, yesterday) + many(10, now) + many(2, monday))), "Late 4+16 | Today 4+6")
    says("menu bar: started work does not push the days out", shape(store(many(8, monday) + many(6, nil, "In Progress"))), "Monday, January 4 8 | Also in progress 3+3")
    says("menu bar: started work of a shown day stands there alone", shape(store(many(12, monday, "In Progress"))), "Monday, January 4 8+4")

    let hiding = store(many(12, monday)); hiding.sift(Sieve(fact: .status, name: "Not Started")); hiding.items.append(work("Hidden", monday, "In Progress")); hiding.reveal(.day(monday))
    expect("menu bar: \"more\" shows every deadline of that day", hiding.page == .days && hiding.sieve == nil && sheet(hiding).lines.count == 13)

    // Every open deadline is in one row, behind one "more", or in the rest
    var seed: UInt64 = 7; func roll(_ n: Int) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int(seed >> 33) % n }
    let sound = (0..<400).allSatisfy { _ in
        let all = (0..<roll(40)).map { work("Work \($0)", roll(5) == 0 ? nil : now.adding(roll(14) - 4), ["Not Started", "In Progress", "On Hold", "Passed"][roll(4)]) }, s = store(all), g = Glance(s), rows = g.parts.flatMap(\.works)
        let top = g.parts.filter { $0.name == .late || $0.name == .today }.reduce(0) { $0 + $1.all }
        return Set(rows.map(\.id)).count == rows.count && !rows.contains(where: \.done) && g.due == top && g.rest >= 0 && g.parts.allSatisfy { $0.hidden != 1 && !$0.works.isEmpty }
            && rows.count + g.parts.reduce(0) { $0 + $1.hidden } + g.rest == s.opened.count && rows.count <= Glance.rows + Glance.begun + 3
    }
    expect("menu bar: nothing twice, nothing lost, the number matches its rows", sound)

    // Nothing due, nothing left, nothing written
    let calm = store(many(4, monday)); says("menu bar: a quiet day names the next one", calm.quiet(Glance(calm)), "Nothing is due today. Next is Monday, with four.")
    let empty = store([]); expect("menu bar: an empty planner", Glance(empty).parts.isEmpty && empty.quiet(Glance(empty)) == "Nothing is written down yet")
    let done = store(many(2, now, "Passed")); expect("menu bar: everything done", Glance(done).due == 0 && done.quiet(Glance(done)) == "Everything is done")

    let t = store(many(2, now)), before = t.items; t.tick(t.items[0]); expect("menu bar: a tick lowers the number and can be undone", Glance(t).due == 1 && t.toast?.undo == true); t.undo(); expect("menu bar: undo brings it back", Glance(t).due == 2 && t.items == before)
}
