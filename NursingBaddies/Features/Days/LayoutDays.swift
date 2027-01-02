import Foundation

extension Store {
    // The same table as on Home, with a band for each day
    func days(_ c: inout Compositor, _ ghosts: [Work]) {
        let all = written, groups = Dictionary(grouping: ghosts + all) { home($0) }, fresh = c.fresh
        opening(&c, .day)
        func put(_ p: Place, _ change: (inout Row) -> Void = { _ in }) {
            let works = (groups[p] ?? []).sorted(by: Store.sooner); var r = line(p); r.taking = works.contains { fresh.contains($0.id) }; change(&r)
            c.band(r, p != .done || unfolded == .done ? works : [], .day)
        }
        put(.today) { r in
            r.says = groups[.today] == nil ? sifting == nil ? statement : "Nothing like this is due today" : piled
            // The deadlines themselves stand on their days, so here they are only named
            let early = all.filter(isEarly).sorted(by: Store.sooner), named = naming(early, c.g.right - c.g.left - Grid.hang)
            r.early = early.prefix(named).map(\.id); r.earlyMore = early.dropFirst(named).map(\.id)
        }
        for d in groups.keys.compactMap({ p -> Date? in if case .day(let d) = p { d } else { nil } }).sorted() { put(.day(d)) }
        if groups[.undated] != nil { put(.undated) }
        if let done = groups[.done] { put(.done) { $0.rest = "\(done.count) finished" } }
    }
    // How many names fit the sentence under Today, with what counts the others
    static let startEarly = "Start early:"
    func naming(_ early: [Work], _ room: CGFloat) -> Int {
        var free = room - Ruler.width(Store.startEarly, Grid.text) - Ruler.width("and twelve more", Grid.text) - 12, n = 0
        for w in early { free -= Ruler.width(w.heading + ",", Grid.text) + 6; if free < 0, n > 0 { break }; n += 1 }
        return n
    }
    func line(_ p: Place) -> Row {
        switch p {
        case .day(let d): Row(id: p, number: d.says("d"), name: d.says("EEEE"), detail: "\(d.says(abs(days(d)) < 200 ? "MMMM d" : "MMMM d, yyyy")), \(away(d))")
        case .undated: Row(id: p, name: "No day yet")
        case .done: Row(id: p, name: "Done today")
        default: Row(id: p, number: today.says("d"), name: "Today", detail: today.says("EEEE, MMMM d"))
        }
    }
    private func away(_ d: Date) -> String { let n = days(d); return n == 0 ? "today" : n == 1 ? "tomorrow" : n == -1 ? "yesterday" : n > 0 ? "in \(n) days" : "\(-n) days ago" }
    // Late work that can go at once
    private var piled: String { let n = sifting == nil ? late.count : 0; return n >= Store.pile ? "\(spelled(n).raised) are past their date." : "" }
}
