import SwiftUI

// One count of the totals, which is also a filter: only deadlines with this type, priority or status
struct Sieve: Hashable {
    let fact: Fact, name: String
    func takes(_ w: Work) -> Bool { switch fact { case .type: w.type == name; case .priority: w.priority == name; case .status: w.status == name; default: true } }
    var title: String { name.isEmpty ? "No type" : name }
    // "high priority", "in progress", "test"
    var words: String { (fact == .priority ? "\(name) priority" : title).lowercased() }
}

// What the top of the page says about the open work below it
struct Totals: Equatable {
    struct Count: Equatable, Identifiable { let sieve: Sieve, n: Int; var id: Sieve { sieve } }
    var whole = 0, finished = 0, says = "", types: [Count] = [], priorities: [Count] = [], statuses: [Count] = []
}

extension Store {
    // Home counts the semester on show. The other pages show every semester, and so do their counts.
    private var counted: [Work] { let t = semester; return page == .home ? items.filter { $0.term == t } : items }

    var totals: Totals {
        let all = counted, open = all.filter { !$0.done }
        // Every group adds up to the whole, so work without a type is counted too
        func group(_ f: Fact, _ name: (Work) -> String, _ order: (String, Int) -> (Int, Int)) -> [Totals.Count] {
            Dictionary(grouping: open, by: name).mapValues(\.count).sorted { order($0.key, $0.value) < order($1.key, $1.value) }.map { Totals.Count(sieve: Sieve(fact: f, name: $0.key), n: $0.value) }
        }
        func at(_ list: [String], _ s: String) -> Int { list.firstIndex(of: s) ?? list.count }
        return Totals(whole: open.count, finished: all.count - open.count, says: crowding(open),
                      types: group(.type, \.type) { s, n in s.isEmpty ? (1, 0) : (0, -n * 100 + at(types, s)) },
                      priorities: group(.priority, \.priority) { s, _ in (at(priorities, s), 0) },
                      statuses: group(.status, \.status) { s, _ in (at(["In Progress", "Not Started", "On Hold"], s), 0) })
    }
    // Where the work piles up: what is late, then the fullest day to come, then the next one
    private func crowding(_ open: [Work]) -> String {
        let late = open.count { isLate($0) }, days = Dictionary(grouping: open.compactMap(\.due).filter { $0 >= today }) { $0 }.mapValues(\.count)
        if late > 0 { return "\(spelled(late).raised) \(late == 1 ? "is" : "are") past \(late == 1 ? "its" : "their") date." }
        guard let most = days.values.max(), let full = days.filter({ $0.value == most }).keys.min() else { return "" }
        return most > 1 ? "\(spelled(most).raised) are due \(longDay(full))." : "The next is due \(longDay(full))."
    }

    // The filter in force. Once nothing matches it any more it rests, so the page is never empty because of it.
    var sifting: Sieve? { sieve.flatMap { s in counted.contains { let w = settling[$0.id] ?? $0; return !w.done && s.takes(w) } ? s : nil } }
    // Ticked work keeps its place until she pauses, so `w` is the deadline as the page shows it
    func passes(_ w: Work, _ s: Sieve?) -> Bool { s.map { !w.done && $0.takes(w) } ?? true }
    func sift(_ s: Sieve?) { settling = [:]; withAnimation(Motion.step) { sieve = s == sieve ? nil : s; open = nil; cursor = nil; blank = nil } }

    // Adding on a band
    func takesBlank(_ p: Place) -> Bool { switch p { case .subject, .today, .day, .undated: true; default: false } }
    func begin(blank p: Place) { guard takesBlank(p) else { return }; settling = [:]; withAnimation(Motion.step) { blank = p; open = nil; cursor = nil } }
    // What is written there belongs to the band. A day in her own words counts more than the one of the band. Returns why it cannot be kept.
    func keep(_ text: String, on p: Place) -> String? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines); if t.isEmpty { return nil }
        let r = read(t, today: today, terms: terms); var w = r.work
        switch p {
        case .subject(let name, let term):
            // Another subject in her words is part of what she wrote here
            if r.hasSubject, w.subject != name { w.title = t }
            w.subject = name; w.term = term
        case .today: if !r.hasDate { w.due = today }
        case .day(let d): if !r.hasDate { w.due = d }
        case .undated: break
        default: return "Nothing can be added here."
        }
        if w.title.isEmpty { return "Write what is due as well." }
        add([w]); return nil
    }
    // Goes to a semester, whichever year it belongs to
    func visit(_ term: Int) { settling = [:]; withAnimation(Motion.step) { year = term / 10; unfolded = latest(in: term / 10) == term ? nil : .semester(term); open = nil; cursor = nil; blank = nil } }
}
