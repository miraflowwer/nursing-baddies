import Foundation

extension Store {
    // From the last thing on the front sheet to its edge, and from there to the page behind it
    static let lip: CGFloat = 20, behind: CGFloat = 28, buttons: CGFloat = 28
    static let deleted = "will be deleted", whichSubject = "Subject?", whichDay = "Day?"

    // What is new and not in the planner yet
    func front(_ c: inout Compositor, _ t: Typed) {
        let n = tasks, wide = c.g.right - c.g.title, name = n.adds + n.changes + n.deletes == 0 || n.adds > 0 ? "New" : "Changes"
        c.open(Row(id: .new, name: name, under: ["not in your", "planner yet"], spoken: "\(name), not in your planner yet"), t.ghosts)
        for w in batch { if let s = c.p.lines[w.id] { c.p.lines[w.id]!.cells = asking(w, s) } }
        // Below the deadlines, whatever the names beside them need: what was understood, what needed no line, and the buttons
        let i = c.p.rows.count - 1; var r = c.p.rows[i], at = t.ghosts.last.flatMap { c.p.lines[$0.id] }.map { $0.y + $0.height - r.y } ?? r.height
        r.says = question.isEmpty ? understoodLast : question
        if !r.says.isEmpty { r.saysAt = at + 14; at = r.saysAt + CGFloat(Ruler.rows(r.says, Grid.small, wide - Store.undoing, most: Compositor.told) - 1) * Grid.note + 8 }
        r.more = [standing(aside), talk == nil ? unlisted(aside) : ""].filter { !$0.isEmpty }
        if !r.more.isEmpty { r.moreAt = at + 14; at += r.more.reduce(4) { $0 + CGFloat(Ruler.rows($1, Grid.small, wide, most: Compositor.told)) * Grid.note + 4 } }
        // An open line has nothing beside its titles, so these fields hold the words of its two buttons and the sentence under them
        if talk == nil { r.subject = adding; r.due = throwing; r.rest = going; r.restAt = at + 12; at = r.restAt + Store.buttons + (r.rest.isEmpty ? 0 : 26) }
        r.height = max(r.height, at); c.p.rows[i] = r
        c.p.edge = r.y + r.height + Store.lip; c.y = c.p.edge! + Store.behind
    }
    // The room Undo takes at the end of what was understood
    static let undoing: CGFloat = 48

    // What a waiting deadline still needs to be told, or that it goes
    private func asking(_ w: Work, _ s: Spot) -> Cells {
        var c = s.cells; if s.form == .open { return c }
        if erased.contains(w.id) { c.due = Store.deleted; c.state = ""; return c }
        if w.subject.isEmpty { c.subject = w.part.isEmpty ? Store.whichSubject : "\(w.part), which subject?" }
        if w.due == nil, w.loose.isEmpty { c.due = Store.whichDay }
        return c
    }

    // MARK: Its words

    var tasks: (adds: Int, changes: Int, deletes: Int) {
        let gone = batch.count { erased.contains($0.id) }, old = batch.count { !erased.contains($0.id) && former($0) != nil }; return (batch.count - gone - old, old, gone)
    }
    // "Add all four to my planner", or for Return "adds all four to your planner". A mixed list says how many of each.
    private func doing(_ add: String, _ change: String, _ delete: String, _ whose: String) -> String {
        let n = tasks, all = [(n.adds, add, "to"), (n.changes, change, "in"), (n.deletes, delete, "from")].filter { $0.0 > 0 }
        return all.count == 1 ? "\(all[0].1) \(them(all[0].0)) \(all[0].2) \(whose) planner" : all.map { "\($0.1) \(spelled($0.0))" }.joined(separator: ", ")
    }
    var adding: String { doing("add", "change", "delete", "my").raised }
    var returning: String { "Return " + doing("adds", "changes", "deletes", "your") }
    // Beside a deletion "throw it away" could mean the deadline itself
    var throwing: String { tasks.adds == batch.count ? "Throw \(them(batch.count)) away" : "Throw the list away" }
    // Where the new ones go: those with a day to it, those due today or late under Today
    private var going: String {
        let n = tasks, new = batch.filter { !erased.contains($0.id) && former($0) == nil }, all = n.adds == batch.count; guard !new.isEmpty else { return "" }
        let done = new.count(where: \.done), today = new.count { home($0) == .today }, none = new.count { home($0) == .undated }, own = new.count - done - today - none
        func verb(_ n: Int, _ one: String, _ more: String) -> String { n == 1 ? one : more }
        let ways = [(own, verb(own, "goes to its own day", "go to their own day")), (today, verb(today, "goes", "go") + " under Today"), (none, verb(none, "has", "have") + " no day yet"), (done, verb(done, "goes", "go") + " to what is done")].filter { $0.0 > 0 }
        if ways.count > 1 { return (all ? "" : "Of what is new, ") + { all ? $0.raised : $0 }(ways.map { "\(spelled($0.0)) \($0.1)" }.joined(separator: ", ")) + "." }
        let one = own > 0 ? "goes to its own day" : today > 0 ? "goes under Today" : none > 0 ? "has no day yet" : "goes to what is done"
        return "\(!all ? "What is new" : new.count == 1 ? "It" : none > 0 ? "None" : "Each one") \(none > 0 && all && new.count > 1 ? "has a day yet" : one)."
    }
    // The first time, the Mac has to download what it needs to understand her
    var fetching: String? { talk.flatMap { t in t.stage == .opening ? t.fetched.map { "Getting English speech files, once: \(Int((min(max($0, 0), 1) * 100).rounded())) percent" } : nil } }

    // While she speaks the caret stands before the deadline her words are about, until she moves it with the arrow keys
    var pointed: Stop? { cursor ?? (talk != nil && spoken.map(isNew) == true ? .work(spoken!) : nil) }
    // The planner is at full strength while she does something in it
    func looksBehind(_ p: Plan) -> Bool {
        guard let edge = p.edge else { return true }; if carrying != nil { return true }; if let unfolded, unfolded != .new { return true }
        return switch pointed {
        // In a week or a month a day is no line
        case .line(let l): (p.row(l)?.y ?? p.slots.first { l == .day($0.day) }?.frame.minY ?? 0) >= edge
        case .work(let id): (p.lines[id]?.y ?? 0) >= edge
        case nil: open.flatMap { p.lines[$0] }.map { $0.y >= edge } ?? false
        }
    }
    // How much of the planner is seen while she looks at the list, also with more contrast. That still lets soft words be read.
    static let dimmed = 0.45, dimmedLess = 0.73
}

extension Grid {
    // The room of a subject's name before the titles
    var naming: CGFloat { title - Grid.gap - left }
}

extension Spot {
    static let removing: CGFloat = 12
    // On which row of the last column a word at its right end stands, and whether what is written there has to give way
    func ending(_ word: String, _ g: Grid) -> (row: Int, covers: Bool) {
        let need = Ruler.width(word, Grid.small) + Spot.removing, room = g.right - g.due, second = height >= base + Grid.step + Grid.closest
        if Ruler.width(cells.due, Grid.text) + need <= room { return (0, false) }
        return second ? (1, !cells.state.isEmpty && Ruler.width(cells.state, Grid.small) + need > room) : (0, true)
    }
}
