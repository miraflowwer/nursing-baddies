import SwiftUI

// Which way the page goes while a year is being turned: 1 to a later year, -1 to an earlier one, 0 at rest
@MainActor enum Turning { static var way: CGFloat = 0, beat = 0 }

extension Store {
    func turnYear(_ on: Bool) { let y = shownYear + (on ? 1 : -1); if years.contains(y) { showYear(y) } }
    func showYear(_ y: Int) {
        let way = y - shownYear; settling = [:]
        MainActor.assumeIsolated {
            Turning.way = Motion.still ? 0 : CGFloat(way.signum()); Turning.beat += 1; let mine = Turning.beat
            // Lines that come and go for another reason stay where they are
            Task { @MainActor in try? await Task.sleep(for: .seconds(0.7)); if Turning.beat == mine { Turning.way = 0 } }
        }
        withAnimation(Motion.step) { year = y; unfolded = nil; open = nil; cursor = nil }
    }

    // The shown semester as a table with a band for each subject. Under it stand the other semesters and the years, as the sheets of a workbook stand under its cells.
    func subjects(_ c: inout Compositor, _ ghosts: [Work]) {
        let all = ghosts + items.filter { !isNew($0.id) }.map { settling[$0.id] ?? $0 }, fresh = c.fresh, year = shownYear, shown = semester, taught = shelves.filter { $0.year == year }
        let known = Set(items.map(\.id)), waiting = batch.filter { !known.contains($0.id) }, sieve = sifting
        // A line being typed for a semester that is not listed stands above those that are, and says where it goes
        let away = Dictionary(grouping: ghosts.filter { $0.term != shown || !taught.contains { $0.id == shown } }) { Place.subject($0.subject, $0.term) }.values.sorted { ($0[0].term, $0[0].subject) < ($1[0].term, $1[0].subject) }
        if let t = taught.first(where: { $0.id == shown }) {
            opening(&c, .subject); typed()
            let mine = all.filter { $0.term == t.id }, named = t.subjects.map(\.name), nameless = (mine + waiting).contains { $0.term == t.id && $0.subject.isEmpty }
            for name in named + (nameless ? [""] : []) {
                let works = mine.filter { $0.subject == name }, todo = works.filter { !$0.done && (fresh.contains($0.id) || passes($0, sieve)) }.sorted(by: Store.sooner), done = works.filter(\.done).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
                let new = waiting.filter { $0.term == t.id && $0.subject == name }
                if sieve != nil, todo.isEmpty, new.isEmpty { continue }
                var r = Row(id: .subject(name, t.id), name: name.isEmpty ? "No subject" : name); r.quiet = todo.isEmpty && new.isEmpty; r.taking = works.contains { fresh.contains($0.id) }
                r.detail = [todo.isEmpty ? done.isEmpty && new.isEmpty ? "Nothing due" : "" : "\(todo.count) to do", new.isEmpty ? "" : unadded(new, c.g.right - c.g.left - Ruler.width(r.name, Grid.folded) - Compositor.beside, begins: todo.isEmpty)].filter { !$0.isEmpty }.joined(separator: ", ")
                // The filter is about open work, so finished work waits until it is taken off
                if !done.isEmpty, sieve == nil { r.rest = "\(done.count) finished" }
                c.band(r, todo + (unfolded == r.id && sieve == nil ? done : []), .subject)
            }
            if sieve == nil { let adding = Row(id: .adding(t.id), name: "Add a subject", quiet: true); if unfolded == adding.id { c.open(adding) } else { c.fold(adding, []) } }
            c.y += Compositor.between
        } else { c.y += c.g.inset; typed() }
        func typed() {
            for works in away {
                let w = works[0]; c.band(Row(id: .subject(w.subject, w.term), name: w.subject.isEmpty ? "No subject" : w.subject, taking: true, detail: w.term / 10 == year ? Term.partName(w.term) : Term.name(w.term)), works, .list)
            }
        }
        c.years(Row(id: .years, name: Term.yearName(year), under: years.map(Term.yearName)))
        for t in taught.reversed() where t.id != shown {
            let whole = items.filter { $0.term == t.id }, left = whole.filter { !$0.done }.count
            c.fold(Row(id: .semester(t.id), name: Term.partName(t.id), quiet: left == 0, rest: whole.isEmpty ? "Nothing written down yet" : left == 0 ? over(whole.count) : "\(left) to do"), [])
        }
        let next = latest(in: year).map(Term.after) ?? year * 10 + 1
        if case .next(let id) = unfolded { c.open(Row(id: .next(id), name: Term.partName(id), spoken: Term.name(id))) }
        else if next / 10 == year, !taught.contains(where: { $0.id == next }) { c.fold(Row(id: .next(next), name: "Start \(Term.partName(next))", quiet: true, rest: taught.isEmpty ? "Not started" : "", spoken: "Start \(Term.name(next))"), []) }
    }
    // "Reflection paper and two more, not added yet". Without the room for a name only their number is said. Her title stays as she wrote it, also where it begins the line.
    func unadded(_ new: [Work], _ room: CGFloat = .infinity, begins: Bool) -> String {
        let end = "not added yet", said = "\(new[0].heading)\(new.count > 1 ? " and \(spelled(new.count - 1)) more" : ""), \(end)"
        return Ruler.width(said, Grid.text) <= room ? said : "\(begins ? spelled(new.count).raised : spelled(new.count)) \(end)"
    }
}

extension Compositor {
    // Between the table and the years, and what stands beside the name on a band: the counts and its commands
    static let between: CGFloat = 28, beside: CGFloat = 340
    // The rule under the shown year lies this far below its name
    static let ruled: CGFloat = 9
    mutating func years(_ line: Row) { var r = line; r.form = .years; r.y = y; r.base = Grid.head; r.height = 56; r.spoken = r.name; p.put(r); y += r.height }
}
