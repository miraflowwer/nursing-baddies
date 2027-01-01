import Foundation

// test/orders.txt is written like test/rambles.txt, and "*" stands for three deadlines said before. Also "! " what was understood, "?? " a question, "~ " a lesson and "+" for adding them.
// A "#" in front needs the real find().
func checkOrders() {
    let base = "Funda quiz on Monday. Pcom quiz on Tuesday. Reflection paper for Ethics on January 14."
    func written(_ r: Ramble) -> [String] { r.works.map { told($0, r.moved.contains($0.id)) } + r.left.map { "? \($0)" } + (r.asks.isEmpty ? [] : ["?? \(r.asks)"]) + r.lessons.map { "~ \($0.heard) > \($0.meant)" } + (r.ended ? ["."] : []) + (r.adds ? ["+"] : []) }
    let quizzes = [day(2027, 1, 4), day(2027, 1, 5)].enumerated().map { n, d in var w = Work(title: "Quiz", subject: "Ethics"); w.type = "Test"; w.due = d; return Candidate(aim: .made(n), work: w, spoken: n) }
    let whole = find("the chemistry quiz", among: quizzes, turn: 1, sorter: Sorter(today: t, terms: Term.standard)) == .none; if !whole { print("orders: some checks wait for find()") }
    for p in ((try? String(contentsOfFile: "test/orders.txt", encoding: .utf8)) ?? "").components(separatedBy: "\n\n") {
        let l = p.split(separator: "\n").map(String.init); guard var first = l.first else { continue }; if first.hasPrefix("#") { if !whole { continue }; first.removeFirst() }; let r = ramble(first.replacingOccurrences(of: "*", with: base), today: t), want = l.dropFirst().joined(separator: "\n")
        says("order: " + first, (written(r) + (want.contains("\n! ") || want.hasPrefix("! ") ? ["! \(r.told)"] : [])).joined(separator: "\n"), want)
    }

    // What waits on the list and what is in the planner
    func work(_ title: String, _ subject: String, _ type: String, _ due: Date?) -> Work { var w = Work(title: title, subject: subject); w.type = type; w.due = due; return w }
    let quiz = work("Quiz", "Fundamentals of Nursing", "Test", day(2027, 1, 4)), exam = work("Exam", "Ethics", "Exam", day(2027, 1, 15)), report = work("Report", "Purposive Communication", "Reporting", day(2027, 1, 12))
    func hear(_ s: String, _ open: Bool = false) -> Ramble { ramble(s, today: t, list: [quiz], planner: [exam, report], open: open) }
    for order in ["Change the deadline to February 30", "Change the date of the Funda quiz to February 30", "Postpone the Funda quiz until February 30"] {
        let result = ramble(base + " " + order + ".", today: t)
        expect(order + " refused: " + result.told, result.told == "There is no February 30" && result.works.map(\.title) == ramble(base, today: t).works.map(\.title))
    }
    expect("a cancelled class keeps the exam", hear("The Ethics class was cancelled.").erased.isEmpty)
    var r = hear("Delete the Funda quiz."); expect("an order deletes what waits on the list", r.erased == [quiz.id] && r.works.isEmpty && r.orders == 1 && r.now == quiz.id)
    r = hear("Delete the Ethics exam."); expect("and what is in the planner", r.erased == [exam.id] && r.changed.isEmpty)
    r = hear("Move the Ethics exam to January 20 at 8."); expect("a changed one keeps its id", r.changed.map(\.id) == [exam.id] && r.changed[0].due == day(2027, 1, 20) && r.changed[0].time == "8:00 AM" && r.now == exam.id && r.works.isEmpty)
    r = hear("Move the Ethics exam to January 20. Make it high priority. Undo that."); expect("one step back in the planner", r.changed.count == 1 && r.changed[0].priority == "Medium" && r.changed[0].due == day(2027, 1, 20) && r.orders == 3)
    r = hear("Delete the Ethics exam. Bring back the Ethics exam."); expect("a deleted one returns to the planner", r.erased.isEmpty && r.changed.isEmpty)
    r = hear("Rename the report to final report. Add to the report: bring a ruler."); expect("name and note of one in the planner", r.changed.count == 1 && r.changed[0].title == "Final report" && r.changed[0].note == "bring a ruler")
    r = hear("The Funda quiz is at 8 am. Make it high priority."); expect("what she said about one on the list goes along", r.works.isEmpty && r.changed.count == 1 && r.changed[0].id == quiz.id && r.changed[0].time == "8:00 AM" && r.changed[0].priority == "High")
    r = hear("Delete everything."); expect("the list is emptied, the planner is not", r.erased == [quiz.id]); r = hear("Delete everything. Undo that."); expect("in one step", r.erased.isEmpty && r.changed.isEmpty)
    r = ramble("Delete everything.", today: t, list: [exam], planner: [exam]); expect("one from the planner is not deleted with the list", r.erased.isEmpty)
    // One that waits on the list with a change is in the planner too
    var later = exam; later.due = day(2027, 1, 18)
    r = ramble("Delete everything.", today: t, list: [later, quiz], planner: [exam, report]); expect("it only leaves the list, as it is in the planner", r.erased == [quiz.id] && r.changed == [exam])
    r = hear("Delete the Ethics exam. Move the report to January 20. Start over."); expect("starting over takes back what was to happen in the planner", r.erased == [quiz.id] && r.changed.isEmpty)
    r = ramble("Bring back the Ethics exam.", today: t, list: [exam], planner: [exam], marked: [exam.id]); expect("one marked in an earlier talk comes back", r.erased.isEmpty && r.changed == [exam] && r.orders == 1)
    r = ramble("Bring back the Ethics exam. Undo that.", today: t, list: [exam], planner: [exam], marked: [exam.id]); expect("and is marked again", r.erased == [exam.id] && r.changed.isEmpty)
    r = ramble("Start over.", today: t, list: [exam], planner: [exam], marked: [exam.id]); expect("starting over clears the mark", r.erased.isEmpty && r.changed == [exam])
    // What she did by hand
    r = ramble(base, today: t); expect("each new one has a number", r.numbers.count == 3 && Set(r.numbers).count == 3); let number = r.numbers; var essay = r.works[2]; essay.title = "Essay on love"; essay.subject = "Pathfit"
    r = ramble(base + " Delete the Funda quiz.", today: t); expect("which stays when another is deleted", r.numbers == Array(number.dropFirst()))
    r = ramble(base + " Delete the Pathfit essay.", today: t, hand: [number[2]: essay]); expect("one she changed by hand is found as she sees it", r.works.map(\.type) == ["Test", "Test"])
    r = ramble(base + " Delete the first one.", today: t, gone: [number[0]]); expect("one she threw away is not counted", r.numbers == [number[0], number[2]])
    r = ramble(base + " Undo that.", today: t, gone: [number[2]]); expect("nor taken back once more", r.numbers == [number[0]])
    var worn = exam; worn.note = "bring a stethoscope"; r = ramble("Remove the stethoscope.", today: t, planner: [worn]); expect("something to bring leaves the note, not the planner", r.erased.isEmpty && r.changed.count == 1 && r.changed[0].note.isEmpty)
    r = hear("Mark the Ethics exam as done."); expect("done has its day", r.changed.count == 1 && r.changed[0].done && r.changed[0].doneOn == t)
    // The last sentence may still change
    r = hear("Pathfit quiz on Friday. Delete the Funda quiz", true); expect("an open order waits", r.erased.isEmpty && r.orders == 0 && r.now == quiz.id && r.works.count == 1)
    r = hear("Pathfit quiz on Friday. Change the", true); expect("and one half said is no deadline", r.works.count == 1 && r.left.isEmpty); r = hear("Pathfit quiz on Friday. Add them", true); expect("so does adding", !r.adds && r.works.count == 1)
    r = ramble(base + " Move the Pcom quiz to", today: t, open: true); expect("nor is half a move", r.works.count == 3 && r.now == r.works[1].id)
    r = ramble(base + " Make the Funda quiz high priority.", today: t); expect("it knows which one she spoke of last", r.now == r.works[0].id && r.orders == 1)
    expect("the same words give the same list", written(ramble(base + " Delete the Funda quiz. Undo that. Change Tuesday to Wednesday.", today: t)) == written(ramble(base + " Delete the Funda quiz. Undo that. Change Tuesday to Wednesday.", today: t)))
    expect("every pattern can be read", Pattern.broken.isEmpty)
}
