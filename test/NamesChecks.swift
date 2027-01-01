import Foundation

// A subject called like two others together, and the order that undo gives back
func checkNames() {
    let today = day(2026, 12, 31); var terms = Term.standard
    terms[terms.count - 1].subjects = ["Anatomy and Physiology", "Anatomy", "Physiology"].map { Subject($0) } + terms[terms.count - 1].subjects
    func named(_ s: String) -> [String] { ramble(s, today: today, terms: terms).works.map(\.subject) }
    expect("a subject called like two others is one", named("Anatomy and Physiology quiz tomorrow") == ["Anatomy and Physiology"])
    expect("and it can stand beside another", named("Ethics and Anatomy and Physiology quiz tomorrow") == ["Ethics", "Anatomy and Physiology"])
    expect("two subjects still share one quiz", named("Anatomy and Ethics quiz tomorrow") == ["Anatomy", "Ethics"])
    let s = Store(today: today); s.items = []
    func say(_ t: String) { s.talk = Talk(stage: .listening); s.vocabulary = Vocabulary(s.terms, s.items, []); s.tally = Tally(s.batch, erased: s.erased, after: s.tally); s.finish(Heard(said: t.split(separator: " ").map { Word(text: String($0)) })); s.talk = nil }
    say("we have a Funda quiz on Monday, an Ethics exam on Tuesday, a Pathfit retdem on Wednesday, a BIOCHEM quiz on Thursday, and a Micropara report on Friday")
    let before = s.batch.map(\.subject); say("delete everything"); let gone = s.batch.isEmpty; s.undo()
    expect("undo brings all five back in their order", before.count == 5 && gone && s.batch.map(\.subject) == before)
}
