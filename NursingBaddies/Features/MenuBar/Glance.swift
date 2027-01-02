import Foundation

// What the menu bar says: which deadlines stand in its window, under which heading, and the number beside the bow. Plain values, without a view.
struct Glance: Equatable {
    enum Name: Hashable { case late, today, day(Date), begun }
    struct Part: Equatable { let name: Name, works: [Work], hidden: Int; var all: Int { works.count + hidden } }
    // Rows in the window, those today always gets when a lot is late, and those for started work at the end
    static let rows = 8, kept = 4, begun = 3
    let parts: [Part], due: Int, rest: Int

    init(_ store: Store) {
        let all = store.opened, late = store.late, today = all.filter { $0.due == store.today }
        var room = Glance.rows, out: [Part] = []
        func put(_ name: Name, _ works: [Work], _ most: Int) {
            guard !works.isEmpty else { return }
            // "and one more" would take the row of the one it hides
            let n = works.count - most == 1 ? works.count : min(works.count, most)
            out.append(Part(name: name, works: Array(works.prefix(n)), hidden: works.count - n)); room -= n
        }
        let forToday = min(today.count, max(Glance.kept, Glance.rows - late.count))
        put(.late, late, Glance.rows - forToday); put(.today, today, forToday)
        let days = Dictionary(grouping: all.filter { !store.isBound($0) && $0.due != nil }) { $0.due! }
        for d in days.keys.sorted() where room > 0 { put(.day(d), days[d]!, room) }
        // A deadline behind "and three more" is counted there already
        let named = Set(out.map(\.name)), begun = all.filter { w in w.status == "In Progress" && !store.isBound(w) && !(w.due.map { named.contains(.day($0)) } ?? false) }
        put(.begun, begun, Glance.begun)
        parts = out; due = late.count + today.count; rest = all.count - out.reduce(0) { $0 + $1.all }
    }
}

extension Store {
    // The name she uses for a subject, such as "Funda RLE"
    func nickname(_ w: Work) -> String {
        let short = terms.first { $0.id == w.term }?.subjects.first { $0.name == w.subject }?.short.last ?? ""
        return [short.isEmpty ? w.subject : short.raised, w.part].filter { !$0.isEmpty }.joined(separator: " ")
    }
    func heading(_ n: Glance.Name) -> String { switch n { case .late: "Late"; case .today: "Today"; case .day(let d): d.says(days(d) < 200 ? "EEEE, MMMM d" : "MMMM d, yyyy"); case .begun: "Also in progress" } }
    func distance(_ n: Glance.Name) -> String { switch n { case .today: today.says("EEEE, MMMM d"); case .day(let d): days(d) == 1 ? "tomorrow" : "in \(spelled(days(d))) days"; default: "" } }
    // The soft words of a row. Its date is said only where the heading does not say it.
    func aside(_ w: Work, in n: Glance.Name) -> String {
        let date = switch n { case .late, .begun: w.due?.says("MMM d") ?? (w.loose.isEmpty ? "No date" : w.loose); default: w.time }
        return [nickname(w), date].filter { !$0.isEmpty }.joined(separator: ", ")
    }
    // Under Today when nothing is due, with the next day that has work
    func quiet(_ g: Glance) -> String {
        for p in g.parts { if case .day(let d) = p.name { return "\(statement). Next is \(longDay(d)), with \(spelled(p.all))." } }
        return statement
    }
    // Shows a part in the planner. A filter would hide some of what "and three more" counted.
    func reveal(_ n: Glance.Name) {
        viewing = nil; sieve = nil; show(.days)
        if case .day(let d) = n { unfold(.day(d)) }
    }
    func counted(_ due: Int) -> String { due == 0 ? "Nursing Baddies" : "Nursing Baddies, \(spelled(due)) due" }
}
