import Foundation

// Which deadline she means. A letter stands for each: "a" one, "a+b" all of them, "a/b" she has to say which, "-" none
func checkReference() {
    func w(_ title: String, _ subject: String, _ type: String, _ due: Date?, note: String = "", time: String = "", part: String = "") -> Work { var w = Work(title: title, subject: subject); w.type = type; w.due = due; w.note = note; w.time = time; w.part = part; return w }
    let funda = w("Quiz", "Fundamentals of Nursing", "Test", day(2027, 1, 4)), pcom = w("Quiz", "Purposive Communication", "Test", day(2027, 1, 5)), ethics = w("Reflection paper", "Ethics", "Assignment", day(2027, 1, 14))
    func run(_ name: String, _ works: [Work], planner: Set<Int> = [], spoken: [Int] = [], turn: Int = 9, listed: Bool = false, _ wants: [(String, String)]) {
        let order = works.indices.filter { !planner.contains($0) } + works.indices.filter { planner.contains($0) }
        let all = order.map { i in Candidate(aim: planner.contains(i) ? .planned(works[i].id) : listed ? .listed(works[i].id) : .made(i), work: works[i], spoken: spoken.indices.contains(i) ? spoken[i] : -1) }
        func letter(_ a: Aim) -> String { let i = all.firstIndex { $0.aim == a }!; return String(UnicodeScalar(UInt8(97 + order[i]))) }
        for (words, want) in wants {
            let got: String; switch find(words, among: all, turn: turn, sorter: Sorter(today: t, terms: Term.standard)) { case .none: got = "-"; case .one(let a): got = letter(a); case .all(let a): got = a.map(letter).sorted().joined(separator: "+") + (a.count == 1 ? "+" : ""); case .several(let a): got = a.map(letter).sorted().joined(separator: "/") }
            says("\(name): \(words)", got, want)
        }
    }
    let three = [funda, pcom, ethics], facts = [("the Funda quiz", "a"), ("the quiz on Tuesday", "b"), ("the one on Tuesday", "b"), ("Pcom", "b"), ("the reflexion paper", "c"), ("both quizzes", "a+b"), ("the chemistry quiz", "-"), ("nail polish", "-"), ("", "-"), ("the Funda paper", "-")]
    let places = [("number two", "b"), ("number 2", "b"), ("the second one", "b"), ("on the 2nd", "b"), ("the last one", "c"), ("the last two", "b+c"), ("the first quiz", "a"), ("the last quiz", "b"), ("second to last", "b"), ("number seven", "-"), ("everything", "a+b+c"), ("the first and the last one", "a+c")]
    let more = [("the quiz", "a/b"), ("all the quizzes", "a+b"), ("the quizzes", "a+b"), ("everything except the paper", "a+b"), ("the Funda quiz and the reflection paper", "a+c"), ("the exam on Monday", "a"), ("the one on January 14", "c"), ("the one on Thursday", "c"), ("the one on the 5th", "b"), ("the one next week", "a/b"), ("the Funda and Pcom quizzes", "a+b"), ("the one on Friday", "-"), ("the task", "-")]
    run("new", three, facts + places + more)
    run("waiting", three, listed: true, facts + places + more)
    run("in the planner", three, planner: [0, 1, 2], facts + places + more)
    run("Funda in the planner", three, planner: [0], facts + [("the quiz", "b"), ("everything", "b+c"), ("the last one", "c"), ("number two", "c")])
    run("Pcom in the planner", three, planner: [1], facts + [("the quiz", "a"), ("everything", "a+c"), ("the last one", "c"), ("number two", "c")])
    run("Ethics in the planner", three, planner: [2], facts + [("the last one", "b"), ("everything", "a+b"), ("number two", "b"), ("it", "a/b")])

    run("spoken of", three, spoken: [1, 3, 2], turn: 4, [("it", "b"), ("that", "b"), ("this one", "b"), ("that quiz", "b"), ("the quiz", "b"), ("the other quiz", "a"), ("the one I just added", "b")])
    run("both just now", three, spoken: [3, 3, 1], turn: 4, [("it", "a/b"), ("the quiz", "a/b"), ("them", "a+b"), ("both", "a+b")])
    run("long ago", three, spoken: [1, 2, 0], turn: 9, [("the quiz", "a/b"), ("it", "b")])
    run("spoken of in the planner", three, planner: [2], spoken: [1, 2, 3], turn: 4, [("it", "c"), ("everything", "a+b")])

    let long = w("Long test", "Ethics", "Test", day(2027, 1, 12), note: "coverage: wound care", time: "8:00 AM"), exam = w("Midterm exam", "Ethics", "Exam", day(2027, 1, 20)), wound = w("Wound care", "Health Assessment", "Retdem", day(2027, 1, 7), time: "1:00 PM", part: "RLE"), last = w("Last test", "Pathfit", "Test", day(2027, 1, 8)), hand = w("Handwashing", "Health Assessment", "Retdem", nil), hw = w("HW 9", "Micropara", "Assignment", nil)
    run("by name", [long, exam, wound, last, hand, hw], [("the long test", "a"), ("the exam", "b"), ("the midterm", "b"), ("the final exam", "a/d"), ("wound care", "c"), ("the wound care test", "a"), ("the RLE one", "c"), ("the one at 8am", "a"), ("the one at 1", "c"), ("the last test", "d"), ("hand washing", "e"), ("homework 9", "f"), ("homework 8", "-"), ("the retdem", "c/e")])
    run("called otherwise", [w("Midterms", "Ethics", "Exam", nil), w("Quiz", "Pathfit", "Test", nil)], [("the exam", "a"), ("the long test", "b"), ("the midterm exam", "a"), ("the last exam", "a"), ("delete", "-")])
    // An exam in the planner is meant before a new test
    run("exam and test", [long, exam], planner: [1], [("the Ethics exam", "b"), ("the Ethics quiz", "a")])

    // Everyday words name no subject, however much they sound like one
    let every = Term.standard.flatMap(\.subjects).map { w("Quiz", $0.name, "Test", day(2027, 1, 4)) }, strange = ["the dressing", "about how to undo a mistake", "nursing", "the nurse", "health", "care", "the nursing form", "a mistake", "the bandage", "the catheter", "the patient", "the thermometer", "the laundry", "the groceries", "the microphone", "the microscope", "the purpose", "the foundation", "the found one", "the funding", "the fan", "the bathroom", "the fitness", "the ethnic food", "the attic", "the economy", "the comic", "the company", "the community", "the messages", "the music", "the picture", "the last dance", "the article", "the heart", "the party", "the magic", "the selfie", "the shelf", "the biology", "the anatomy", "the phone", "the window", "the medicine", "the morning", "the kitchen", "the nursing quiz"]
    run("everyday", every, strange.map { ($0, "-") })
    run("everyday in the planner", three, planner: [0, 1, 2], strange.map { ($0, "-") })
    run("names", every.filter { $0.subject.contains(" of ") || $0.subject == "Ethics" || $0.subject == "Health Economics" }, [("Funda", "a"), ("fundamentals", "a"), ("the Fundamentals of Nursing quiz", "a"), ("the Funda nursing quiz", "a"), ("the econ one", "b"), ("the economics quiz", "b"), ("Ethics", "c")])

    // A delete does not look into the notes
    let demo = w("Wound care", "Health Assessment", "Retdem", day(2027, 1, 7), note: "bring a stethoscope and the consent form")
    for planner in [false, true] {
        let one = [Candidate(aim: planner ? .planned(demo.id) : .made(0), work: demo, spoken: 1)], sorter = Sorter(today: t, terms: Term.standard)
        for words in ["the stethoscope", "the consent form", "the form", "everything except the stethoscope", "the stethoscope and the form"] { expect("without notes: \(words)", find(words, among: one, turn: 2, sorter: sorter, notes: false) == .none) }
        for words in ["the retdem", "wound care", "the assessment retdem", "it"] { expect("without notes: \(words)", find(words, among: one, turn: 2, sorter: sorter, notes: false) == .one(one[0].aim)) }
        for words in ["the stethoscope", "the consent form"] { expect("with notes: \(words)", find(words, among: one, turn: 2, sorter: sorter) == .one(one[0].aim)) }
    }
}
