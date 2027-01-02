import Foundation

// The app's words, worked out from her work
extension String { var raised: String { prefix(1).uppercased() + dropFirst() } }

// A part of an open deadline that can be changed
enum Fact { case subject, type, priority, date, status, time, lead }
struct Piece: Equatable { let text: String; var fact: Fact? }
// What can be done with an open deadline, in its last row
enum Command: Hashable {
    case putBack, rest, start, file, link, delete, leave(keeps: Bool)
    var rawValue: String { switch self { case .putBack: "Put back"; case .rest: "Not today"; case .start: "Work on it today"; case .file: "Add a file"; case .link: "Add a link"; case .delete: "Delete"; case .leave(let keeps): keeps ? "Keep it" : "Leave it out" } }
}

extension Store {
    static let prompt = "Write what to bring, the coverage or the room"
    private static let spelledWords = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
    static func spelled(_ n: Int) -> String { (0...12).contains(n) ? spelledWords[n] : n > 12 ? "\(n)" : NumberFormatter.localizedString(from: n as NSNumber, number: .spellOut) }
    func spelled(_ n: Int) -> String { Store.spelled(n) }
    func them(_ n: Int) -> String { n == 1 ? "it" : n == 2 ? "both" : "all \(spelled(n))" }
    // In a sentence "Monday" is enough within a week; other days need their date
    func longDay(_ d: Date) -> String { let n = days(d); return n == 0 ? "today" : n == 1 ? "tomorrow" : (2..<7).contains(n) ? d.says("EEEE") : d.says(abs(n) < 200 ? "MMMM d" : "MMMM d, yyyy") }
    // In a column every date has the same form, so they can be compared at a glance
    func when(_ d: Date) -> String { let n = days(d); return n == 0 ? "Today" : n == 1 ? "Tomorrow" : d.says(abs(n) < 200 ? "EEE, MMM d" : "MMM d, yyyy") }
    func dated(_ w: Work) -> String { w.due.map(when) ?? (w.loose.isEmpty ? "No date" : w.loose.raised) }

    // Said under Today when nothing is due, so an empty day is never mistaken for a missing one
    var statement: String {
        if items.isEmpty { return "Nothing is written down yet" }
        if opened.isEmpty { return "Everything is done" }
        return items.contains { $0.done && $0.doneOn == today && $0.due == today } ? "Nothing else is due today" : "Nothing is due today"
    }

    // What sets a deadline apart from the ones around it. An ordinary one that is not started says nothing.
    func state(_ w: Work) -> String {
        if w.done { return w.status }
        let late = w.due.map { -days($0) } ?? 0
        return [late > 0 ? "\(late) \(late == 1 ? "day" : "days") late" : "", ["In Progress": "in progress", "On Hold": "on hold"][w.status] ?? ""].filter { !$0.isEmpty }.joined(separator: ", ").raised
    }
    func weight(_ w: Work) -> String { "\(w.priority) priority".lowercased().raised }

    // The two columns beside a title. What the line itself already says is left out: a day its date, a subject its name.
    func cells(_ w: Work, on p: Place, _ form: Spot.Form) -> Cells {
        if form == .open { return Cells(subject: w.course.isEmpty ? "No subject" : w.course, kind: w.type.isEmpty ? "No type" : w.type, weight: weight(w), due: dated(w), state: w.status.lowercased().raised, time: w.time) }
        let kind = [w.type, w.priority == "Medium" || w.done ? "" : weight(w).lowercased()].filter { !$0.isEmpty }.joined(separator: ", ").raised
        var c = Cells(subject: w.course, kind: kind, due: dated(w), state: [w.time, state(w)].filter { !$0.isEmpty }.joined(separator: ", "))
        if case .subject = p { c.subject = kind.isEmpty ? w.part : kind; c.kind = kind.isEmpty ? "" : w.part }
        if case .day = p { c.due = w.time; c.state = state(w) }
        if p == .undated, w.loose.isEmpty { c.due = "" }
        // Both do not fit the last column of a small window, so the time of a changed one stands beside its type
        if p == .new, let was = changed(w) { c.state = was.raised; c.kind = [w.type, w.time, w.priority == "Medium" || w.done ? "" : weight(w).lowercased()].filter { !$0.isEmpty }.joined(separator: ", ").raised }
        if p == .new, w.done { c.state = "Done" }
        // Until she has looked at it
        if p != .new, justAdded.contains(w.id) { c.state = c.state.isEmpty ? "New" : "New, \(c.state.prefix(1).lowercased())\(c.state.dropFirst())" }
        if form == .slim { c.kind = ""; c.state = "" }
        return c
    }
    // What the list would change in a deadline of the planner. The column has room for the first, and short words.
    func changed(_ w: Work) -> String? { former(w).map { changes(w, $0).first ?? "no change" } }
    private func changes(_ w: Work, _ old: Work) -> [String] {
        let day = old.due.map { d in (0...1).contains(days(d)) ? when(d).lowercased() : d.says(abs(days(d)) < 200 ? "MMM d" : "MMM d, yyyy") }
        return [((old.due, old.loose) != (w.due, w.loose), day.map { "was \($0)" } ?? "had no day"), (old.time != w.time, old.time.isEmpty ? "had no time" : "was \(old.time)"), (old.title != w.title, "new name"), (old.course != w.course || old.term != w.term, "new subject"), (old.type != w.type, "new type"),
                (old.priority != w.priority, "new priority"), (old.status != w.status, "new status"), (old.note != w.note, old.note.isEmpty ? "note added" : "new note"), (old.files != w.files, "new files"), (old.lead != w.lead, "new start")].filter(\.0).map(\.1)
    }

    // Only what would change something is offered
    func commands(_ w: Work) -> [Command] { isNew(w.id) ? (w.done ? [.putBack] : []) + [.leave(keeps: erased.contains(w.id))] : (w.done ? [.putBack] : !isNow(w) ? [.start] : isBound(w) ? [] : [.rest]) + [.file, .link, .delete] }

    // What the typed words were taken to mean, before they are added
    func understood(_ w: Work) -> String { let all = facts(w).joined(separator: ", "); return w.course.isEmpty ? all.raised : all }
    private func facts(_ w: Work) -> [String] { [w.course, w.type.lowercased(), w.time, w.priority == "Medium" ? "" : weight(w).lowercased()].filter { !$0.isEmpty } }
    // The same as one sentence, for the menu bar. Names, RLE, AM and the names of days keep their capitals.
    func preview(_ w: Work) -> String {
        let day = dated(w), named = w.due.map { !(0...1).contains(days($0)) } ?? false
        return ([w.heading] + facts(w) + [named ? day : day.prefix(1).lowercased() + day.dropFirst()]).joined(separator: ", ")
    }
    func spoken(_ w: Work) -> String {
        let old = former(w), goes = isNew(w.id) && erased.contains(w.id)
        return [(goes || !isNew(w.id) ? "" : old == nil ? "New: " : "Changed: ") + w.heading, goes ? Store.deleted : "", w.course, w.type, w.done ? isNew(w.id) ? "done" : w.status : w.due == nil ? dated(w) : "due \(longDay(w.due!))", w.time, w.done ? "" : state(w).lowercased(), goes ? "" : old.map { let all = changes(w, $0); return all.isEmpty ? "no change" : all.joined(separator: ", ") } ?? "", w.priority == "Medium" ? "" : weight(w).lowercased(), w.note, w.files.isEmpty ? "" : w.files.count == 1 ? "1 file" : "\(w.files.count) files"].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    static func ahead(_ n: Int) -> String { n == 0 ? "on the day" : "\(n) \(n == 1 ? "day" : "days")" }
    // Beside a name in a narrow column: the day within two weeks, then the date
    func brief(_ w: Work) -> String { w.due.map { $0.says(days($0) < 14 ? "EEE d" : "MMM d") } ?? "No day" }
    // Where several deadlines stand: "Wednesday, January 12 and 14, one without a day". More days than this are not named one by one.
    static let named = 4
    func whereabouts(_ works: [Work]) -> String {
        let dates = Set(works.compactMap(\.due)).sorted(), bare = works.count { $0.due == nil }; var parts: [String] = []
        if dates.count > Store.named { parts = ["\(longDay(dates[0])) to \(longDay(dates.last!))"] }
        else {
            // Within a week a day has its name; dates of one month share the name of the month
            var month: Date?, numbers: [String] = []
            func close() { if let m = month { parts.append("\(m.says("MMMM")) " + (numbers.count > 1 ? numbers.dropLast().joined(separator: ", ") + " and " : "") + numbers.last!) }; month = nil; numbers = [] }
            for d in dates {
                if (0..<7).contains(days(d)) || abs(days(d)) >= 200 { close(); parts.append(longDay(d)) }
                else { if month != monthStart(d) { close(); month = monthStart(d) }; numbers.append(d.says("d")) }
            }
            close()
        }
        if bare > 0 { parts.append("\(bare == works.count ? them(bare) : spelled(bare)) without a day") }
        return parts.joined(separator: ", ")
    }
    // Why a deadline is under Today or Start early, or when it will be. The number of days can be changed.
    func reason(_ w: Work) -> [Piece] {
        func say(_ s: String) -> [Piece] { s.split(separator: " ").map { Piece(text: String($0)) } }
        if w.done { return w.doneOn.map { say("Finished on \($0.says("EEEE, MMMM d"))") } ?? [] }
        if w.status == "In Progress", !isBound(w) { return say("Under Start early while it is in progress") }
        guard let d = w.due else { return say("Comes under Start early once it has a date or is in progress") }
        let left = days(d), n = leadDays(w), from = d.adding(-n)
        if left <= 0 { return say(left == 0 ? "Under Today because it is due today" : "Under Today because its date has passed") }
        if w.status == "On Hold" { return say("Waits for its day while it is on hold") }
        return say(isClose(w) ? isNew(w.id) ? "Goes under Start early," : "Under Start early since \(longDay(from))," : "Comes under \(n == 0 ? "Today" : "Start early") \(["today", "tomorrow"].contains(longDay(from)) ? "" : "on ")\(longDay(from)),") + [Piece(text: n == 0 ? "the day itself" : Store.ahead(n), fact: .lead)] + (n == 0 ? [] : say("before it is due"))
    }

    // One line finds anything: every word has to appear in the name, subject, notes or files
    func matches(_ text: String) -> [Work] {
        let words = text.split(separator: " ").map(String.init); if text.count < 2 || words.isEmpty { return [] }
        let curTerms = terms
        var shorts: [Int: [String: [String]]] = [:]
        shorts.reserveCapacity(curTerms.count)
        // Backwards, so the first of two alike counts, as in subject(_:_:)
        for t in curTerms.reversed() {
            var map: [String: [String]] = [:]
            for s in t.subjects.reversed() { map[s.name] = s.short }
            shorts[t.id] = map
        }
        let all = opened + items.filter(\.done).sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
        return all.filter { w in
            let extra = w.subject.isEmpty ? [] : (shorts[w.term]?[w.subject] ?? [])
            return words.allSatisfy { q in
                if !w.title.isEmpty && w.title.localizedStandardContains(q) { return true }
                if !w.subject.isEmpty && w.subject.localizedStandardContains(q) { return true }
                if !w.part.isEmpty && w.part.localizedStandardContains(q) { return true }
                if !w.type.isEmpty && w.type.localizedStandardContains(q) { return true }
                if !w.note.isEmpty && w.note.localizedStandardContains(q) { return true }
                if !w.files.isEmpty {
                    for f in w.files where !f.name.isEmpty && f.name.localizedStandardContains(q) { return true }
                }
                if !extra.isEmpty {
                    for s in extra where !s.isEmpty && s.localizedStandardContains(q) { return true }
                }
                return false
            }
        }
    }
}
