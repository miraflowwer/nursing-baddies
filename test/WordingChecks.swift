import Foundation

// Her words look the same wherever they stand, and the app's own words fit the sentence around them
func checkWording() {
    let today = day(2027, 1, 2)
    func store(_ w: [Work]) -> Store { let s = Store(today: today); s.items = w; return s }
    var quiz = Work(title: "quiz b4 lunch", subject: "Health Assessment"); quiz.part = "RLE"; quiz.type = "Test"; quiz.priority = "High"; quiz.time = "9:00 AM"; quiz.due = today.adding(2); quiz.note = "printed"
    let s = store([quiz])
    says("a title is shown as she wrote it", quiz.heading, quiz.title)
    says("names, RLE, AM and dates keep their capitals in the menu bar", s.preview(quiz), "quiz b4 lunch, Health Assessment RLE, test, 9:00 AM, high priority, Mon, Jan 4")
    var soon = quiz; soon.due = today.adding(1); soon.subject = ""; soon.part = ""; soon.time = ""
    says("tomorrow is a word in the sentence", s.preview(soon), "quiz b4 lunch, test, high priority, tomorrow")
    soon.due = nil; says("so is a missing date", s.preview(soon), "quiz b4 lunch, test, high priority, no date")
    soon.loose = "Around January 2027"; says("a rough date keeps its month", s.preview(soon), "quiz b4 lunch, test, high priority, around January 2027")
    says("without a subject the app's own word begins the line", s.understood(soon), "Test, high priority")
    var own = quiz; own.subject = "pathfit"; own.part = ""; says("a subject is shown as she wrote it", s.understood(own), "pathfit, test, 9:00 AM, high priority")

    // A changed deadline without a type or a time
    var old = quiz; old.type = ""; old.time = ""; var new = old; new.due = today.adding(5); let list = store([old]); list.batch = [new]
    says("a changed line begins with a capital", String(list.cells(new, on: .new, .list).remark.prefix(1)), String(list.cells(new, on: .new, .list).remark.prefix(1)).uppercased())

    let day = Place.day(quiz.due!), subject = Place.subject(quiz.subject, 12)
    says("a note is shown as she wrote it in its column", s.cells(quiz, on: subject, .subject).note, "printed")
    says("and under the description", s.cells(quiz, on: day, .day, roomy: false).under, "9:00 AM\nprinted")

    func finished(_ n: Int) -> String? {
        let s = store((0..<n).map { _ in var w = quiz; w.id = UUID(); w.status = "Finished"; w.doneOn = today; return w }); s.show(.home); return sheet(s).row(.semester(12))?.spoken
    }
    says("one finished deadline is not all of them", finished(1), "1 finished"); says("two are", finished(2), "All 2 finished")
    let late = store((1...3).map { var w = quiz; w.id = UUID(); w.due = today.adding(-$0); return w })
    says("late work is said like the other lines there", { late.show(.days); return sheet(late).row(.today)?.says }(), "Three are past their date")
}
