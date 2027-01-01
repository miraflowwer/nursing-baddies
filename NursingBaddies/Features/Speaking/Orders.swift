import Foundation

// Talking to the list: "delete the Funda quiz", "undo that", "change Monday to Tuesday". Between the orders the sorter reads her sentences as before.
// All she said is read again each time, so nothing is kept between two readings and the same words always give the same list.
struct Orders {
    // A deadline in all that is undone: one she just said by its number, one from the list or the planner by its id
    private enum Key: Hashable { case made(Int), work(UUID) }
    private enum Value: Equatable { case made(Sorter.Made), work(Work) }
    private enum Act { case delete, set([Sorter.Piece], name: String = ""), name(String), note(String), cover(String), unnote(String), shift(Int) }
    private struct State { var sorter: Sorter, changed: [UUID: Work] = [:], erased: Set<UUID> = [], spoken: [UUID: Int] = [:], returned: Set<UUID> = [], now: Key? = nil, after = false }
    // How it was before a sentence or an order. Of several deadlines in one sentence, undo takes back one at a time.
    private struct Step { let was: State; var said = false, edit: Int? = nil, key: Key? = nil }
    // Words replaced in an earlier sentence
    private struct Edit { var line: Int; let was: String, told: String, lessons: [Vocabulary.Lesson] }
    private typealias Pool = [(c: Candidate, key: Key, made: [Int])]

    private var state: State, steps: [Step] = [], lines: [String], edits: [Edit] = [], count = 0, last = 0, at = 0, again = false, sign = 0
    // Which deadlines an order fits, while she has not said which of them she means
    private var asked: (act: Act, aims: Pool, line: Int)?
    private var asking = false, done: String?, told = "", asks = "", lessons: [Vocabulary.Lesson] = [], turns: [Int: Int] = [:], vocab: Vocabulary? = nil
    private let start: State, list: [Work], planner: [Work], open: Bool, hand: [Int: Work], thrown: Set<Int>

    init(_ sorter: Sorter, _ lines: [String], _ list: [Work], _ planner: [Work], _ open: Bool, _ hand: [Int: Work], _ gone: Set<Int>, _ marked: Set<UUID>) {
        start = State(sorter: sorter, erased: marked); state = start; self.hand = hand; thrown = gone; self.lines = lines; self.open = open; self.list = list
        self.planner = planner.filter { w in !w.done && !list.contains { $0.id == w.id } }; own = Dictionary(planner.map { ($0.id, $0) }) { a, _ in a }
    }
    // What is in the planner, also of those that wait on the list with a change
    private let own: [UUID: Work]

    // MARK: Her words for an order

    static let adding = "(?:(?:okay|ok|please|now|then|just|(?:can|could) you|you can)[ ,]+)*(?:add|save) (?:them all|it all|all of (?:them|it|these|those)|them|it|all|everything|both|these|those|the list)(?: (?:now|please|in|to (?:my|the|our) (?:planner|list)))*"
    private static let polite = "(?:(?:okay|ok|so|no|wait|actually|sorry|oops|oh|hey|and|then|now|also|please|kindly|but|just|hm+|um+|uh+|well|alright|let'?s|go ahead and|you can|i need you to|(?:can|could|would|will) you|(?:i|we)(?: would|'d)? (?:like|want)(?: you)?(?: to)?|i wanna)[ ,]+)*"
    // These are orders anywhere, the others only where a clause begins, because "we need to remove nail polish" is a note
    private static let anywhere = "delete|undo|erase|scratch (?:that|this|it)|bring back|bring (?:it|that|this|them|(?:the|my) [^,]{2,40}?) back|change(?= .+ (?:to|into) )|replace(?= .+ (?:with|by) )|rename(?= .+ (?:to|as|into) )|start over(?=[ .,]*$|,| and | with | from )|never ?mind(?=[ .]*$|,| that| it)|'?wag na(?: pala)?"
    private static let clause = "remove|cancel|drop|take out|take|clear|get rid of|move|make|reschedule|postpone|push|set|switch|add|put|call|mark|forget (?:that|this|it)|(?:i|we) (?:said|meant)"
    private static let begin = "(?<![\\p{L}\\p{N}'])(?<!\\b(?:a|the|no|not|any|don't|didn't) )(\(polite))(\(anywhere)|\(clause))(?![\\p{L}\\p{N}'])"
    private static let must = "(?:\\b(?:to|must|should|will|cannot|not|never)|n't|'ll|gotta|gonna)\\s*$"
    private static let pointer = "it|that|this|that one|this one|them|those|these"
    // Another statement behind an order: "delete the quiz, and we have a retdem on Friday"
    private static let more = "(?:\\s*[,;]|\\s)\\s*(?:(?:and|then|but|also|plus|so)[ ,]+)*(?=(?:there(?:'s| is| are)|(?:i|we) (?:also |still |just )*(?:have|need|got|must|should)|(?:i|we)'(?:ve|ll|m|re|d)|don'?t forget|remind me)\\b)"
    private static let why = "[, ]+(?:because|since|kasi|as it|(?:it|they|that) (?:was|were|is|got|has been)|it's) .*$"
    private static let field = "(?:the |its |their |his |her )?(date|day|deadline|due date|time|subject|type|priority|status|name|title)"

    // MARK: Reading

    mutating func read() {
        repeat {
            again = false; state = start; steps = []; count = 0; last = 0; asked = nil; told = ""; asks = ""; lessons = []; turns = [:]; undone = [:]; at = 0
            while at < lines.count, !again { line(); at += 1 }
        } while again
    }
    private mutating func line() {
        let s = lines[at]; defer { turns[at] = state.sorter.turn }
        if s.hasPrefix("\u{E000}") { return mark(Int(s.dropFirst()) ?? -1) }
        // The end of what she says may still become another order
        let final = open && at == lines.count - 1
        if let a = asked, let aims = answer(s, a.aims) { if final { state.now = aims[0].key; return }; asked = nil; asks = ""; return apply(a.act, aims) }
        for m in Pattern.all(Orders.begin, in: s) {
            let front = String(s[..<m.lowerBound]).trimmingCharacters(in: .whitespaces), whole = String(s[m.lowerBound...])
            guard let p = Pattern.find(Orders.beginHead, in: whole)?.parts else { continue }
            let led = Pattern.find(Orders.must, in: front) != nil, starts = front.isEmpty || ",;:".contains(front.last!) || !p[1].isEmpty
            let always = Pattern.find(Orders.alwaysPat, in: p[2]) != nil || Pattern.find(Orders.alwaysExtraPat, in: p[2]) != nil
            guard always || starts && !led else { continue }
            // Each part becomes a sentence of its own, so a second reading takes them the same way
            var t = self; t.asking = asked != nil; t.asked = nil; t.asks = ""; if !front.isEmpty { t.ordinary(front); t.turns[at] = t.state.sorter.turn; t.split([front, whole]); t.at += 1 }
            guard let rest = t.order(p[2].lowercased(), p[3], sure: starts && !led, dry: final) else { continue }
            if final { state = t.state; asked = nil; asks = ""; return }
            // Where an earlier sentence has changed, a sign stands in place of the order
            t.split([t.again ? "\u{E000}\(t.sign)" : t.done ?? String(whole.dropLast(rest.count)), rest].filter { !$0.isEmpty }); t.done = nil; self = t; return
        }
        if final, denies(s, dry: true) { return }
        // "The quiz was cancelled", if there is one
        if let m = Pattern.find(Orders.cancelledPat, in: s), namesDeadline(m.parts[1], in: state.sorter) { var t = self; t.asked = nil; t.asks = ""; if t.take(m.parts[1], sure: false, always: false, dry: final) != nil { self = t; return } }
        // The rest of an order that has only begun: "change cruise", "move the Pcom quiz to"
        if final, let m = Pattern.find(Orders.partialMovePat, in: s), case .one(let a)? = hits(m.parts[1]) { state.now = a[0].key; asked = nil; asks = ""; return }
        if final, Pattern.find(Orders.partialOrderPat, in: s) != nil { asked = nil; asks = ""; return }
        if let rest = about(s) { if !final { asked = nil; asks = ""; apply(.set(rest), pool().filter { $0.key == state.now }) }; return }
        // The first words of an answer
        if final, asked != nil, s.split(separator: " ").count < 3 { return }
        asked = nil; asks = ""
        if let m = Pattern.find(Orders.dontOrderPat, in: s), hits(m.parts[1]) != nil { return }
        ordinary(s)
    }
    private mutating func split(_ parts: [String]) { lines.replaceSubrange(at...at, with: parts); for i in edits.indices where edits[i].line > at { edits[i].line += parts.count - 1 } }

    private mutating func ordinary(_ s: String) {
        if denies(s, dry: false) { return }
        // "The Pcom quiz was moved to Thursday and the Funda quiz to Tuesday" are two
        if let m = Pattern.find("^(.+? \\b\(Speech.changed) (?:to|for|on) .+?)(?:,? and|,) ((?:the |our |my )?[^,]+?) (?:to|on) ([^,]+)$", in: s), facts(m.parts[3]) != nil, let who = facts(m.parts[2]), sorts(who).contains(.type) { ordinary(m.parts[1]); return ordinary("\(m.parts[2]) is moved to \(m.parts[3])") }
        let was = state; state.sorter.read(s); state.after = false; told = ""; label()
        // One she just said has not moved in the planner, it only has another day now
        for i in state.sorter.made.indices where state.sorter.made[i].moved { let id = state.sorter.made[i].id; if let old = was.sorter.made.first(where: { $0.id == id }), !old.moved, Tally.match(was.sorter.work(old), moved: false, among: standing) == nil { state.sorter.made[i].moved = false } }
        if plain(was.sorter.made) != plain(state.sorter.made) { steps.append(Step(was: was, said: true)) }
        // The deadline it was about. One that is on the list or in the planner already is that one.
        let turn = state.sorter.turn
        if let m = state.sorter.made.last(where: { $0.touched == turn }) { state.now = .made(m.id) }
    }
    // "The Pcom quiz is on Thursday, not Tuesday", "the quiz isn't on Tuesday, it's on Thursday": about one she named before
    private mutating func denies(_ s: String, dry: Bool) -> Bool {
        let front = "^\(Orders.polite)", be = "(?:is|are|was)(?: (?:due|scheduled|set))?"
        var who = "", old: [Sorter.Piece]?, new: [Sorter.Piece]?
        if let m = Pattern.find("\(front)(?:(it|that|this)'s|(.+?) \(be)) (.+?),? (?:and )?not (.+)$", in: s) {
            (who, new, old) = (m.parts[1] + m.parts[2], facts(m.parts[3]), facts(m.parts[4])); if old == nil, new?.contains(where: { !$0.time.isEmpty }) == true { old = facts("at \(m.parts[4])") }; if new == nil { return false } }
        else if let m = Pattern.find("\(front)(.+?) (?:isn't|wasn't|aren't|is not|was not)(?: due)? ([^,;]+?)(?:(?:[,;]? but |[,;] )(?:(?:it's|it is|that's)(?: due)? )?(.+?))?[ ,;]*$", in: s) { (who, old, new) = (m.parts[1], facts(m.parts[2]), m.parts[3].isEmpty ? [] : facts(m.parts[3])) }
        guard let old, let new, new.isEmpty || !sorts(old).isDisjoint(with: sorts(new)), !sorts(old).contains(.type), case .one(let a)? = hits(who), a.count == 1 else { return false }
        if new.isEmpty {
            // Only what is wrong was said. Then that day is gone and the right one may follow.
            guard let d = old[0].due else { return false }; if dry || d != a[0].c.work.due { state.now = a[0].key; return true }
            var p = Sorter.Piece("", ""); p.undated = true; apply(.set([p]), a); told = "Took the day off \(name(a[0].c.work))"; return true
        }
        if dry { state.now = a[0].key } else { apply(.set(new), a) }; return true
    }
    private var standing: [Work] { (list + planner).filter { !state.erased.contains($0.id) }.map { state.changed[$0.id] ?? $0 } }
    // A deadline keeps its number for as long as she speaks. A copy of one gets its own.
    private mutating func label() {
        var seen: Set<Int> = [0]; for i in state.sorter.made.indices where !seen.insert(state.sorter.made[i].id).inserted { last += 1; state.sorter.made[i].id = last; seen.insert(last) }
    }
    private func plain(_ all: [Sorter.Made]) -> [Sorter.Made] { all.map(plain) }
    private func plain(_ m: Sorter.Made) -> Sorter.Made { var m = m; m.turn = 0; m.touched = 0; return m }

    // "It's for Ethics", after an order or about another one than the last she named
    private func about(_ s: String) -> [Sorter.Piece]? {
        guard let now = state.now, let m = Pattern.find("^\(Orders.polite)(?:it|that|this)(?:'s| is| should be| will be| has to be|'ll be)(?: (?:also|actually|really|now|only|just))* (.+)$", in: s), let p = facts(m.parts[1]) else { return nil }
        let made = state.sorter.made.last, other = p.contains { $0.course != nil && !$0.dated } && made?.course != nil && made!.touched == state.sorter.turn
        return state.after || made.map { now != .made($0.id) } ?? true || other ? p : nil
    }

    // MARK: Understanding an order

    // Carries it out and returns what stands behind it, or nothing when it is none
    private mutating func order(_ verb: String, _ said: String, sure: Bool, dry: Bool) -> String? {
        var body = said, rest = ""
        func cut(_ p: String) { if let m = Pattern.find(p, in: body) { rest = String(body[m.at.upperBound...]) + (rest.isEmpty ? "" : " " + rest); body = String(body[..<m.at.lowerBound]) } }
        // A step back needs no more words
        if Pattern.find("^(?:scratch|never|'?wag|forget|start over)", in: verb) != nil || verb == "undo", Pattern.find("^(?:(?:that|this|it|the last (?:one|thing|step|change|order)|my last (?:change|order)|the (?:change|deletion|delete))\\b|[ .,]*$)", in: body) != nil {
            let tail = verb.hasPrefix("start") ? Pattern.swap("^(?:and |with |from (?:the )?(?:beginning|scratch|zero|start))", "", in: body) : Pattern.swap("^(?:that|this|it|the last \\w+|my last \\w+|the (?:change|deletion|delete))?(?: one)?[ .,]*", "", in: body)
            if dry { return "" }; verb.hasPrefix("start") ? clear() : back(); asking = false; return tail
        }
        if verb == "undo", let m = Pattern.find("^(?:everything|it all|all(?: of (?:it|them|that|this))?(?: (?:the |my |those )?(?:changes|orders))?)[ .,]*$", in: body) {
            if !dry { step(nil); empty(); state.erased = start.erased; state.now = nil; told = "Took back everything" }; return String(body[m.at.upperBound...])
        }
        if verb.hasPrefix("start over") { if dry { return "" }; clear(); return Pattern.swap("^(?:and |with |from (?:the )?(?:beginning|scratch|zero|start)[ .,]*)+", "", in: body) }
        if ["delete", "erase", "remove", "clear", "take out", "cancel"].contains(verb), let m = Pattern.find("^(?:everything|it all|them all|all(?: of (?:it|them|these|those))?|the (?:whole |entire )?list|(?:all )?the deadlines)(?:[ .]*$|[,;] *| (?=and |then ))", in: body) { if !dry { clear() }; return dry ? "" : String(body[m.at.upperBound...]) }
        cut(Orders.more)
        // The next order in the same sentence
        if verb == "add" { body = said; rest = ""; cut("\\s*[,;]\\s*(?:and |also |then )+(?=(?:there(?:'s| is| are)|(?:i|we) (?:also )?have|(?:i|we)'ve)\\b)") } else { cut(Orders.cutNextOrderPat) }
        body = body.trimmingCharacters(in: CharacterSet(charactersIn: " .,;"))
        // "The Funda quiz to Wednesday and the Pcom quiz to Thursday": the second half is an order of its own
        if ["change", "switch", "move", "reschedule", "postpone", "push", "set"].contains(verb) {
            for c in Pattern.all("(?:\\s*,|\\s)\\s*(?:(?:and|then|also)\\s+)+|\\s*,\\s*", in: body) {
                let one = String(body[..<c.lowerBound]), two = String(body[c.upperBound...]), to = " (?:back )?(?:to|on|into|until)"
                guard Pattern.find("\(to) ", in: one) != nil, let m = Pattern.find("^(.+?)\(to) (.+)$", in: two) else { continue }
                // "And the priority to high"
                let field = Pattern.find("^\(Orders.field)$", in: m.parts[1]) != nil; guard field || split(m.parts[2]) != nil && (hits(m.parts[1]) != nil || verb == "change" && facts(m.parts[1]) != nil) else { continue }
                done = "\(verb) \(one)"; body = one; rest = join("\(field ? "change" : verb) \(two)", rest); break
            }
        }
        // "To February 30"
        if ["change", "move", "reschedule", "postpone", "push", "set"].contains(verb), let m = halves(body, "(?:to|on|until|for)").last {
            var p = Sorter.Piece(m.1, ""), reader = state.sorter; reader.said = Sorter.Said(); _ = reader.understand(&p); if p.void, !p.dated, p.rest.isEmpty { if !dry { pause(); told = "There is no \(m.1)" }; return rest }
        }
        // "One week later", "back a week"
        if ["change", "make", "move", "reschedule", "postpone", "push", "set"].contains(verb), let m = Pattern.find(Orders.shiftPat, in: body), m.parts[4].isEmpty == false || Pattern.find(" (?:by|back|up|forward) ", in: body) != nil, let n = m.parts[2].hasPrefix("a") ? 1 : Hearing.figure(m.parts[2]), let f = hits(m.parts[1]) {
            let less = ["earlier", "before", "sooner"].contains(m.parts[4].lowercased()) || m.parts[4].isEmpty && Pattern.find(" up ", in: body) != nil
            return settle(.shift(n * (m.parts[3].lowercased() == "week" ? 7 : 1) * (less ? -1 : 1)), f, m.parts[1], dry: dry) ? rest : nil
        }
        switch verb {
        case "mark":
            if let m = Pattern.find("^(.+?)(?: as)? (?:already )?(done|finished|complete|completed|passed|submitted)$", in: body), let f = hits(m.parts[1]) { var p = Sorter.Piece("", ""); p.status = ["done", "passed", "submitted"].contains(m.parts[2].lowercased()) ? "Passed" : "Finished"; return settle(.set([p]), f, m.parts[1], dry: dry) ? rest : nil }
            guard let m = Pattern.find("^(.+?)(?: as)? ((?:in progress|on hold|not (?:yet )?started|(?:very |super |really )*(?:high|low|medium|important|urgent))\\b.*)$", in: body), let (p, more) = split(m.parts[2]), let f = hits(m.parts[1]) else { return nil }
            return settle(.set(p), f, m.parts[1], dry: dry) ? join(follow(more), rest) : nil
        case "delete", "erase", "remove", "cancel", "drop", "take out", "get rid of": return take(body, sure: sure, always: ["delete", "erase"].contains(verb), dry: dry).map { join($0, rest) }
        case "take", "put", "call":
            if verb == "take", let m = Pattern.find("^(.+?) (?:out|off)(?: of)?(?: (?:the|my) list)?$", in: body) { return take(m.parts[1], sure: sure, always: false, dry: dry).map { join($0, rest) } }
            if verb == "put", let m = Pattern.find("^(.+?) back(?: (?:on|in|to) (?:the|my) list)?$", in: body) { return restore(m.parts[1], bring: true, sure: false, dry: dry) ? rest : nil }
            if verb == "call", let m = Pattern.find("^(\(Orders.pointer)) (?!me\\b|him\\b|her\\b|off\\b)(.+)$", in: body), let f = hits(m.parts[1]) { return settle(.name(bare(m.parts[2])), f, m.parts[1], dry: dry) ? rest : nil }
            return nil
        case "undo": return restore(body, bring: false, sure: sure, dry: dry) ? rest : nil
        case "add":
            let (to, note): (String, String)
            if let m = Pattern.find("^(?:a note )?(?:to|for|on) (.+?)(?:\\s*[:,]\\s*(?:that |to )?|\\s+(?:that )?(?=(?:to )?(?:bring|wear|use|read|review|study|buy|print|it|coverage|covers|we|i|need)\\b))(.+)$", in: body) { (to, note) = (m.parts[1], m.parts[2]) }
            else if let m = Pattern.find("^(?!an? |another |the )(.+?) to (the .+|my .+|\(Orders.pointer))$", in: body) { (to, note) = (m.parts[2], m.parts[1]) } else { return dry && Pattern.find("^(?:a note )?(?:to|for) ", in: said) != nil ? "" : nil }
            guard let f = hits(to) else { return nil }; return settle(.note(Sorter.clean(note, start: Speech.filler)), f, to, dry: dry) ? rest : nil
        case "rename":
            guard let m = Pattern.find("^(.+?) (?:to|as|into) (.+)$", in: body) else { return nil }
            return resolve(.name(bare(m.parts[2])), m.parts[1], sure: sure, dry: dry) ? rest : nil
        case "i said", "i meant", "we said", "we meant":
            guard let m = Pattern.find("^(.+?),? (?:and )?not (.+)$", in: said) else { return nil }; return change(m.parts[2], m.parts[1], sure: false, dry: dry) ? "" : nil
        case "make":
            if let m = Pattern.find("^(\(Orders.pointer)) (?:to |into )?(.+)$", in: body) { guard let (p, more) = split(m.parts[2]), let f = hits(m.parts[1]) else { return nil }; return settle(.set(p), f, m.parts[1], dry: dry) ? join(follow(more), rest) : nil }
            guard let m = Pattern.find("^(?!an? )(.+?),? ((?:very |super |really |top )*(?:high|low|medium|important|urgent)\\b.*|(?:in progress|on hold|not started)\\b.*|due .+|(?:an?|into an?) .+)$", in: body), let (p, more) = split(m.parts[2]), let f = hits(m.parts[1]) else { return nil }
            return settle(.set(p), f, m.parts[1], dry: dry) ? join(follow(more), rest) : nil
        case "move", "reschedule", "postpone", "push", "set":
            for m in halves(body, "(?:back |up )?(?:to|for|on|until|till|into)") { if let (p, more) = split(m.1), let f = hits(m.0) { return settle(.set(p), f, m.0, dry: dry) ? join(follow(more), rest) : nil } }
            // "Move it tomorrow"
            if let m = Pattern.find("^(\(Orders.pointer)) (.+)$", in: body), let (p, more) = split(m.parts[2]), p[0].dated || !p[0].time.isEmpty, let f = hits(m.parts[1]) { return settle(.set(p), f, m.parts[1], dry: dry) ? join(follow(more), rest) : nil }
            return nil
        case "change", "switch", "replace":
            let all = halves(body, verb == "replace" ? "(?:with|by)" : "(?:to|into)"); guard !all.isEmpty else { return nil }
            // "To January 16, and bring rubber shoes": what stands behind the day is said for itself
            for m in all { if let (p, more) = split(m.1), !more.isEmpty, p.contains(where: \.says), let k = body.range(of: more, options: .backwards), change(m.0, String(body[..<k.lowerBound].dropFirst(m.0.count)).replacingOccurrences(of: "^\\s*(?:to|into|with|by)\\s+|(?:[\\s,]|\\band\\b)*$", with: "", options: .regularExpression), sure: false, dry: dry) {
                done = "\(verb) " + String(body[..<k.lowerBound]).replacingOccurrences(of: "(?:[\\s,]|\\band\\b)*$", with: "", options: .regularExpression); return join(follow(more), rest)
            } }
            for (n, m) in all.enumerated() { if change(m.0, m.1, sure: sure && verb != "switch" && n == all.count - 1, dry: dry) { return rest } }
            return nil
        default:
            guard verb.hasPrefix("bring") else { return nil }
            let who = Pattern.find("^bring (.+) back$", in: verb)?.parts[1] ?? body; if Pattern.find("^(?:\(Orders.pointer))?$", in: who) != nil { if !dry { back() }; return verb == "bring back" ? rest : join(body, rest) }
            return restore(who, bring: true, sure: sure, dry: dry) ? (verb == "bring back" ? rest : join(body, rest)) : nil
        }
    }
    // What to bring belongs to the one the order was about
    private func follow(_ s: String) -> String { Pattern.find("^(?:bring|wear|use)\\b", in: s) == nil ? s : "add to it: \(s)" }
    private func join(_ a: String, _ b: String) -> String { [a, b].filter { !$0.isEmpty }.joined(separator: ", ") }
    private func bare(_ s: String) -> String { Pattern.swap("^(?:(?:an?|the|my|our) )+", "", in: s.trimmingCharacters(in: CharacterSet(charactersIn: " .,;:"))) }
    // Every place where the first half may end
    private func halves(_ s: String, _ word: String) -> [(String, String)] { Pattern.all("\\s+\(word)\\s+", in: s).map { (String(s[..<$0.lowerBound]), String(s[$0.upperBound...])) }.filter { !$0.0.isEmpty && !$0.1.isEmpty } }

    // Only a day, a time, a subject, a type, a priority or a status, said in one or several pieces
    private func facts(_ s: String) -> [Sorter.Piece]? { guard let (p, more) = split(s), more.isEmpty else { return nil }; return p }
    private func split(_ s: String) -> ([Sorter.Piece], String)? {
        var out: [Sorter.Piece] = [], reader = state.sorter; reader.said = Sorter.Said(before: state.sorter.said.before)
        let all = reader.pieces(s.trimmingCharacters(in: CharacterSet(charactersIn: " .,;:")))
        for (n, one) in all.enumerated() {
            var p = Sorter.Piece(Pattern.swap("^(very high|high|medium|low|very low)(?:er)?$", "$1 priority", in: one.whole.trimmingCharacters(in: .whitespaces)), "")
            guard reader.understand(&p), p.says || p.course != nil || p.kind != nil || !p.part.isEmpty, p.topic.isEmpty, p.note.isEmpty, p.rest.isEmpty || p.kind != nil && p.rest.lowercased() == p.word.lowercased(), n == 0 || p.kind == nil else {
                return out.isEmpty ? nil : (out, all[n...].enumerated().map { ($0 == 0 ? "" : $1.joiner) + $1.whole }.joined())
            }
            out.append(p)
        }
        return out.isEmpty ? nil : (out, "")
    }
    private enum Sort { case day, time, subject, type, priority, status }
    private func sorts(_ all: [Sorter.Piece]) -> Set<Sort> {
        Set(all.flatMap { p in [(p.dated, Sort.day), (!p.time.isEmpty, .time), (p.course != nil || !p.part.isEmpty, .subject), (p.kind != nil, .type), (!p.priority.isEmpty, .priority), (!p.status.isEmpty, .status)].filter(\.0).map(\.1) })
    }

    // MARK: Which one she means

    // All there is, in the order she sees it. What she said about a deadline from the list or the planner belongs to that one.
    private func pool(heard: Bool = false) -> Pool {
        var mine: Pool = [], used: [UUID: (Work, [Int], Int)] = [:]; let old = standing
        for (i, m) in state.sorter.made.enumerated() {
            let w = state.sorter.work(m); if w.title.isEmpty || thrown.contains(m.id) { continue }
            if let (o, now) = Tally.match(w, moved: m.moved, among: old.filter { used[$0.id] == nil }) { used[o.id] = (now, [m.id], m.touched) } else { mine.append((Candidate(aim: .made(i), work: heard ? w : hand[m.id] ?? w, spoken: m.touched), .made(m.id), [m.id])) }
        }
        func known(_ w: Work, _ aim: Aim) -> Pool.Element { let u = used[w.id]; return (Candidate(aim: aim, work: u?.0 ?? w, spoken: max(u?.2 ?? -1, state.spoken[w.id] ?? -1)), .work(w.id), u?.1 ?? []) }
        let ids = Set(list.map(\.id)); return old.filter { ids.contains($0.id) }.map { known($0, .listed($0.id)) } + mine + old.filter { !ids.contains($0.id) }.map { known($0, .planned($0.id)) }
    }
    private enum Hit { case one(Pool), several(Pool) }
    private func hits(_ words: String, _ among: Pool? = nil) -> Hit? {
        // She sees what she changed by hand, but may have said this before she changed it
        if among == nil { return look(words, pool()) ?? (hand.isEmpty ? nil : look(words, pool(heard: true))) }; return look(words, among!)
    }
    // "Remove the dressing" is no order about a Nursing quiz: what only sounds alike has to be in the title or the note
    private func isNear(_ words: String, _ w: Work) -> Bool {
        var p = Sorter.Piece(words, ""), s = state.sorter; s.said = Sorter.Said(); _ = s.understand(&p)
        func cut(_ s: String) -> [String] { s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) }
        let own = cut(p.rest).filter { $0.count > 3 && Pattern.find(Orders.placeWordsPat, in: $0) == nil }
        if p.course != nil || p.kind != nil || p.says || !p.part.isEmpty || own.isEmpty || Pattern.find(Orders.placeInWordsPat, in: words) != nil { return true }
        let called = cut("\(w.title) \(w.note)"), all = called + cut("\(w.subject) \(w.part) \(w.type)") + state.sorter.terms.flatMap(\.subjects).filter { $0.name == w.subject }.flatMap(\.short).flatMap(cut)
        return own.contains { o in all.contains { $0.hasPrefix(o) || $0.count > 3 && o.hasPrefix($0) } || called.contains { $0.count > 3 && Hearing.apart(Hearing.sound(o), Hearing.sound($0)) <= 0.3 } }
    }
    private func cut(_ s: String) -> [String] { s.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).map { $0.count > 3 && $0.hasSuffix("s") && !$0.hasSuffix("ss") ? String($0.dropLast()) : $0 } }
    private func alike(_ a: String, _ b: String) -> Bool { a == b || min(a.count, b.count) > 3 && Hearing.apart(Hearing.sound(a), Hearing.sound(b)) <= 0.3 }
    // None of her words is in the title, the subject or the type, but some are in the note
    private func isNoted(_ words: String, _ w: Work) -> Bool {
        var p = Sorter.Piece(words, ""), s = state.sorter; s.said = Sorter.Said(); _ = s.understand(&p); if p.course != nil || p.says || !p.part.isEmpty || p.kind.map({ $0.name != .thing }) ?? false { return false }
        let own = cut(bare(words)).filter { $0.count > 2 && Pattern.find(Orders.notedStopPat, in: $0) == nil }, title = cut("\(w.title) \(w.course) \(w.type)"), note = cut(w.note)
        return !own.isEmpty && !own.contains { o in title.contains { $0 == o || cut(w.title).contains($0) && alike(o, $0) } } && own.contains { o in note.contains { alike(o, $0) } }
    }
    // A note without one of the things in it: "bring a stethoscope and gloves"
    private func without(_ words: String, _ note: String) -> String {
        let own = cut(words).filter { $0.count > 2 && !["the", "and"].contains($0) }
        return note.components(separatedBy: "; ").compactMap { part -> String? in
            let front = Pattern.find("^(?:bring|wear|use|need|buy|print|coverage:)\\s+(?:own )?", in: part)?.parts[0] ?? "", all = Pattern.swap("\\s*,\\s*(?:and\\s+)?|\\s+and\\s+", "\n", in: String(part.dropFirst(front.count))).components(separatedBy: "\n"), left = all.filter { x in !cut(x).contains { c in own.contains { alike($0, c) } } }
            return left.count == all.count ? part : left.isEmpty ? nil : front + (left.count == 1 ? left[0] : left.dropLast().joined(separator: ", ") + " and " + left.last!)
        }.joined(separator: "; ")
    }
    private static let place = "ones?|first|second|third|fourth|fifth|last|latest|newest|other|number|both|all|every\\w*|it|that|this|them|those|these"
    private func look(_ words: String, _ all: Pool) -> Hit? {
        let who = words.trimmingCharacters(in: CharacterSet(charactersIn: " .,;:")); if all.isEmpty || who.isEmpty { return nil }
        func of(_ a: [Aim]) -> Pool { a.compactMap { x in all.first { $0.c.aim == x } } }
        if Pattern.find(Orders.pointerFullPat, in: who) != nil, let now = state.now, let x = all.first(where: { $0.key == now || $0.made.contains { now == .made($0) } }) { return .one([x]) }
        switch find(who, among: all.map(\.c), turn: state.sorter.turn, sorter: state.sorter) {
        case .none: return nil
        case .one(let a): let x = of([a]); return x.contains { !isNear(who, $0.c.work) } ? nil : .one(x)
        case .all(let a): return a.isEmpty ? nil : .one(of(a))
        case .several(let a): return .several(of(a))
        }
    }
    // The next sentence says which: "the one on Tuesday", "both"
    private func answer(_ s: String, _ among: Pool) -> Pool? {
        let t = Pattern.swap(Orders.answerStripPat, "", in: s).trimmingCharacters(in: CharacterSet(charactersIn: " .,")), named = Pattern.find("\\b(?:ones?|both|all|first|second|third|last|latter|former|neither|none)\\b", in: t) != nil
        guard t.split(separator: " ").count <= 8, Pattern.find("\\b(?:there|have|has|another|also|need|is|are)\\b", in: t) == nil else { return nil }
        if Pattern.find("^(?:both|all)(?: of them)?$", in: t) != nil { return among }
        if Pattern.find("^the former$|^the latter$", in: t) != nil { return [t.hasSuffix("former") ? among.first! : among.last!] }
        var p = Sorter.Piece(t, ""), s = state.sorter; s.said = Sorter.Said(); _ = s.understand(&p); let fits = p.due.map { d in among.filter { $0.c.work.due == d } } ?? among
        // A type beside a new day is another deadline, not an answer
        guard named || p.kind == nil || !p.dated || !fits.isEmpty, !fits.isEmpty, p.rest.split(separator: " ").count <= 4 else { return nil }
        if case .one(let a)? = hits(t, fits) { return a }
        return p.dated && fits.count == 1 && (p.rest.isEmpty || named) ? fits : nil
    }
    // Finds the one an order is about and carries it out, or says that there is none
    private mutating func resolve(_ act: Act, _ words: String, sure: Bool, dry: Bool) -> Bool {
        if let f = hits(words) { return settle(act, f, words, dry: dry) }; guard sure else { return false }; if !dry { miss(words) }; return true
    }
    private mutating func miss(_ words: String) { let w = words.trimmingCharacters(in: CharacterSet(charactersIn: " .,;:")); pause(); told = Pattern.find(Orders.pointerOptPat, in: w) != nil ? "Nothing here to change" : "Nothing here fits \(Pattern.find("^(?:the|my|our|an?|all|every|both)\\b", in: w) == nil ? "\u{201C}\(w)\u{201D}" : w)" }
    private mutating func settle(_ act: Act, _ f: Hit, _ words: String, dry: Bool) -> Bool {
        switch f {
        case .one(let a): if dry { state.now = a[0].key } else { apply(act, a) }
        case .several(let a): if dry { state.now = a[0].key } else { pause(); asked = (act, a, at); asks = question(words, a) }
        }
        return true
    }
    // "Which quiz? The one on Monday or the one on Tuesday?"
    private func question(_ words: String, _ a: Pool) -> String {
        var p = Sorter.Piece(words, ""), s = state.sorter; s.said = Sorter.Said(); _ = s.understand(&p); let word = Pattern.find("^\(Pattern.words(Sorter.Kind.any))$", in: p.word) != nil ? p.word.lowercased() : "one", w = a.map(\.c.work)
        func days(_ d: Date) -> String { let n = cal.dateComponents([.day], from: s.today, to: d).day!; return n == 0 ? "today" : n == 1 ? "tomorrow" : (2..<7).contains(n) ? "on \(d.says("EEEE"))" : "on \(d.says("MMMM d"))" }
        func apart(_ all: [String]) -> Bool { Set(all).count == all.count && !all.contains("") }
        let dates = w.map { $0.due.map { "the one \(days($0))" } ?? ($0.loose.isEmpty ? "the one without a date" : "the one \($0.loose.lowercased().hasPrefix("week") ? "in the w" + $0.loose.dropFirst() : $0.loose.prefix(1).lowercased() + $0.loose.dropFirst())") }, courses = w.map { $0.course.isEmpty ? "the one without a subject" : "the one for \($0.course)" }
        let names = apart(dates) ? dates : apart(courses) ? courses : zip(w, dates).map { "\u{201C}\($0.heading)\u{201D}, \($1)" }
        return "Which \(word)? " + (a.count > 3 ? "There are \(a.count) of them" : (names.dropLast().joined(separator: ", ") + " or " + names.last!).raised + "?")
    }

    // MARK: Carrying it out

    private mutating func pause() { state.sorter.pause(); state.after = true; told = ""; asks = "" }
    private mutating func step(_ key: Key?, edit: Int? = nil) { steps.append(Step(was: state, edit: edit, key: key)); count += 1; pause() }
    private func name(_ w: Work) -> String { "\u{201C}\(w.heading)\u{201D}" + (w.subject.isEmpty ? "" : " for \(w.subject)") }

    private mutating func apply(_ act: Act, _ all: Pool) {
        guard !all.isEmpty else { return }; step(all.count == 1 ? all[0].key : nil); var said = ""
        for x in all { said = apply(act, x) }
        state.now = value(state, all.last!.key) == nil && !isOld(all.last!.key) ? nil : all.last!.key
        if all.count > 1 { if case .delete = act { said = "Deleted \(all.count)" } else { said = "Changed \(all.count)" } }; told = said
    }
    private func isOld(_ k: Key) -> Bool { if case .work = k { return true }; return false }
    private mutating func apply(_ act: Act, _ x: Pool.Element) -> String {
        var w = x.c.work; let turn = state.sorter.turn, i = state.sorter.made.firstIndex { .made($0.id) == x.key }
        if case .delete = act { drop(x.made); if case .work(let id) = x.key { state.changed[id] = nil; state.erased.insert(id) }; return "Deleted \(name(w))" }
        if let i {
            var m = state.sorter.made[i]; m.touched = turn
            switch act {
            case .set(let all, let called):
                for p in all {
                    // Only a deadline in the planner can move. This one is new, and has another day.
                    if p.undated { m.due = nil; m.loose = "" }; let moved = m.moved; m.take(p); m.moved = moved
                    if let c = p.course { m.course = c; m.part = p.part; m.named = true } else if !p.part.isEmpty { m.part = p.part; m.named = m.course != nil }
                    // A paper that is a quiz after all is no "quiz paper"
                    if let k = p.kind { m.head = m.head.isEmpty || m.word.isEmpty || m.kind?.name == .thing ? p.word : Pattern.swap(Pattern.words(NSRegularExpression.escapedPattern(for: m.word)), NSRegularExpression.escapedTemplate(for: p.word), in: m.head); m.kind = k; m.word = p.word }
                }
                if !called.isEmpty { m.called = called }
            case .name(let s): m.called = s
            case .note(let s): m.notes.append(s); m.slot = .note
            case .cover(let s): m.topic = s; m.slot = .topic; m.notes.removeAll { $0.lowercased().hasPrefix("coverage") }
            case .unnote(let s): m.notes = m.notes.map { without(s, $0) }.filter { !$0.isEmpty }; m.topic = without(s, m.topic); m.slot = .title
            case .shift(let n): if let d = m.due { m.due = d.adding(n) }
            case .delete: break
            }
            state.sorter.made[i] = m; w = state.sorter.work(m)
        } else if case .work(let id) = x.key {
            switch act {
            case .set(let all, let called):
                for p in all {
                    if p.undated { w.due = nil; w.loose = "" }; if p.dated { w.due = p.due; w.loose = p.due == nil ? p.loose : "" }; if !p.time.isEmpty { w.time = p.time }; if !p.priority.isEmpty { w.priority = p.priority }; if !p.status.isEmpty { w.status = p.status; w.doneOn = w.done ? state.sorter.today : nil }
                    if let c = p.course { w.subject = c.name; w.term = c.term; w.part = p.part } else if !p.part.isEmpty { w.part = p.part }
                    if let k = p.kind { if let (type, was) = Sorter.kind(of: w.title) { w.title = type == "Assignment" ? p.word.raised : Pattern.swap(Pattern.words(NSRegularExpression.escapedPattern(for: was)), NSRegularExpression.escapedTemplate(for: p.word), in: w.title).raised }; w.type = k.type }
                    if !p.span.isEmpty { w.note += (w.note.isEmpty ? "" : "; ") + p.span }
                }
                if !called.isEmpty { w.title = called.raised }
            case .name(let s): w.title = s.raised
            case .note(let s): w.note += (w.note.isEmpty ? "" : "; ") + s
            case .cover(let s): w.note = (["coverage: \(s)"] + w.note.components(separatedBy: "; ").filter { !$0.isEmpty && Pattern.find("^coverage|^for (?:\(Speech.chapter))", in: $0) == nil }).joined(separator: "; ")
            case .unnote(let s): w.note = without(s, w.note)
            case .shift(let n): if let d = w.due { w.due = d.adding(n) }
            case .delete: break
            }
            // What she said about it is in here now
            drop(x.made); state.changed[id] = w; state.spoken[id] = turn
        }
        switch act {
        case .set(let all, _):
            let s = sorts(all), says = [s.contains(.subject) ? w.course : "", s.contains(.type) ? w.type.lowercased() : "", s.contains(.day) ? w.due?.says("EEEE, MMMM d") ?? w.loose.prefix(1).lowercased() + w.loose.dropFirst() : "", s.contains(.time) ? w.time : "", s.contains(.priority) ? "\(w.priority.lowercased()) priority" : "", s.contains(.status) ? w.status.lowercased() : ""]
            return "Changed \(name(w)): \(says.filter { !$0.isEmpty }.joined(separator: ", "))"
        case .name: return "Renamed it to \u{201C}\(w.heading)\u{201D}"
        case .cover(let s): return "Changed the coverage of \(name(w)) to \(s)"
        case .unnote(let s): return "Took \(s) out of the note of \(name(w))"
        case .shift: return w.due.map { "Changed \(name(w)): \($0.says("EEEE, MMMM d"))" } ?? "\(name(w)) has no day yet"
        case .note: return "Added a note to \(name(w))"
        case .delete: return ""
        }
    }
    private mutating func drop(_ ids: [Int]) { for id in ids { if let i = state.sorter.made.firstIndex(where: { $0.id == id }) { state.sorter.erase(i) } } }

    // Returns the words behind the ones it deleted
    private mutating func take(_ words: String, sure: Bool, always: Bool, dry: Bool) -> String? {
        let body = Pattern.swap("\\s+(?:from|off|on|in) (?:the|my) (?:list|planner)$", "", in: Pattern.swap(Orders.why, "", in: words)); if body.isEmpty { return dry && always ? "" : nil }
        // "Delete the Funda quiz, Ethics exam on Friday": from the piece on that nothing fits, it is another sentence
        let all = state.sorter.pieces(body); func text(_ r: ArraySlice<Sorter.Piece>) -> String { r.enumerated().map { ($0 == 0 ? "" : $1.joiner) + $1.whole }.joined() }
        for n in stride(from: all.count, to: 0, by: -1) {
            let who = text(all[..<n]); guard Pattern.find("\\b(?:is|are|has|have|was)\\b", in: who) == nil, let f = hits(who) else { continue }
            // Each piece has to be about one of them, or it is a new deadline that a looser look took along
            if n > 1, all[..<n].contains(where: { hits($0.whole) == nil }) { continue }
            // "Remove the stethoscope": that is only something to bring, so the deadline stays
            let found: Pool; switch f { case .one(let a), .several(let a): found = a }
            let act: Act = found.allSatisfy { isNoted(who, $0.c.work) } ? .unnote(bare(who)) : .delete
            return settle(act, f, who, dry: dry) ? text(all[n...]) : nil
        }
        guard always, sure else { return nil }; if !dry { miss(all.first?.whole ?? body) }; return text(all.dropFirst())
    }
    private mutating func clear() {
        step(nil); empty()
        // One from the planner only leaves the list, as it is there. That is told by returning it unchanged.
        for w in list { if let was = own[w.id] { state.changed[w.id] = was; state.returned.insert(w.id) } else { state.erased.insert(w.id) } }
        state.now = nil; told = "The list is empty"
    }

    private mutating func empty() { while !state.sorter.made.isEmpty { state.sorter.erase(0) }; state.changed = [:]; state.erased = []; state.returned = [] }

    // MARK: Changing words

    private mutating func change(_ old: String, _ new: String, sure: Bool, dry: Bool) -> Bool {
        var x = old, y = new
        // "The date of the quiz", "the quiz's time", "the time"
        if let m = Pattern.find(Orders.fieldStartPat, in: x) ?? Pattern.find("^(.+?)'s (date|day|deadline|due date|time|subject|type|priority|status|name|title)$", in: x).map({ ($0.at, [$0.parts[0], $0.parts[2], $0.parts[1]]) }) {
            x = m.parts[2].isEmpty ? "it" : m.parts[2]; let f = m.parts[1].lowercased(); if f == "name" || f == "title" { return resolve(.name(bare(y)), x, sure: sure, dry: dry) }
            if f == "time", Pattern.find("^\\d{1,2}(?::\\d\\d)?$", in: y) != nil { y = "at " + y }
        }
        if let m = Pattern.find("^(?:the |its )?(?:coverage|topics?) (?:of|for|on) (.+)$|^(?:the|its) (?:coverage|topics?)$", in: x) ?? Pattern.find("^(.+)'s (?:coverage|topics?)$", in: x) { return resolve(.cover(Pattern.swap("^(?:about|on) ", "", in: bare(y))), m.parts[1].isEmpty ? "it" : m.parts[1], sure: sure, dry: dry) }
        // "The Funda quiz from Monday"
        if let m = Pattern.find("^(.+) from (.+)$", in: x), facts(m.parts[2]) != nil { x = m.parts[1] }
        let now = facts(y), was = facts(x), pointing = Pattern.find("^(?:\(Orders.pointer))$", in: x) != nil
        if let now {
            // "Monday" to "Tuesday": it was the word that was wrong. With a type she names a deadline, so that is looked for first.
            let old = sorts(was ?? []), typed = old.contains(.type), alike = !pointing && was != nil && old.isSubset(of: sorts(now))
            if !typed, alike, replace(x, y, dry: dry, exact: true) { return true }
            if let f = hits(x) { return settle(.set(now), f, x, dry: dry) }
            if typed, alike, replace(x, y, dry: dry, exact: true) { return true }
        } else {
            let f = hits(x), name = bare(y); var p = Sorter.Piece(y, ""), reader = state.sorter; reader.said = Sorter.Said(); _ = reader.understand(&p)
            // "To a surprise quiz on Friday": a name and a day
            if p.says, !p.rest.isEmpty, p.topic.isEmpty, p.note.isEmpty, let f { return settle(.set([p], name: bare(p.rest)), f, x, dry: dry) }
            if case .several? = f, was?.contains(where: { $0.kind != nil }) == true { return settle(.name(bare(y)), f!, x, dry: dry) }
            // Her new words keep the subject the old ones named
            var other = Sorter.Piece(x, ""); reader.said = Sorter.Said(); _ = reader.understand(&other); if let c = other.course, p.course == nil, !other.rest.isEmpty, !bare(y).isEmpty { y = "\(c.name) \(bare(y))" }
            if !pointing, replace(x, y, dry: dry, exact: false) { return true }
            if let f { return settle(.name(name), f, x, dry: dry) }
        }
        if !sure { return false }; if !dry { miss(x) }; return true
    }
    private static let beginHead = "^\(begin)[ ,:]*(.*)$"
    private static let alwaysPat = "^(?:\(anywhere))$"
    private static let alwaysExtraPat = "^(?:change|replace|rename)$|^bring .*back$"
    private static let cancelledPat = "^\(polite)(.+?) (?:is|was|got|has been|is now) (?:cancell?ed|called off)[ .]*$"
    private static let partialMovePat = "^\(polite)(?:move|reschedule|postpone|push|set|switch|make|mark) (.+?)(?: (?:back|up))?(?: (?:to|for|on|until|into|as)(?: \\S+)?)?$"
    private static let partialOrderPat = "^\(polite)(?:delete|undo|erase|scratch|bring back|change|replace|rename|add to)\\b"
    private static let dontOrderPat = "^\(polite)(?:don't|do not) (?:delete|remove|erase|undo|change) (.+)$"
    private static let cutNextOrderPat = "(?:\\s*[,;]|\\s)\\s*(?=(?:\\b(?:and|then|but|also)[ ,]+)+\(polite)(?:\(anywhere)|\(clause))\\b)|\\s*[,;]\\s*(?=\(polite)(?:\(anywhere)|\(clause))\\b)"
    private static let shiftPat = "^(.+?)(?: (?:to|by|back|up|forward))* (an?|\(Hearing.number)) (day|week)s?(?: (later|after|earlier|before|sooner|back))?$"
    private static let pointerFullPat = "^(?:\(pointer))$"
    private static let pointerOptPat = "^(?:\(pointer))?$"
    private static let answerStripPat = "^\(polite)(?:(?:yes|yeah|i mean|i meant|it's|that's|delete|remove|for|on)[ ,]+)*"
    private static let fieldStartPat = "^\(field)(?:$| (?:of|for|on) (.+)$)"
    private static let placeWordsPat = "^(?:\(place))$"
    private static let placeInWordsPat = Pattern.words(place)
    private static let notedStopPat = "^(?:\(place)|thing|note|and|from|for|the|with)$"
    private static let replaceSkipPat = "^\(polite)(?:delete|undo|bring back)\\b"
    private static let counted = "^(?:\(Speech.weekday)|\(Hearing.month)|tomorrow|today|tonight|morning|afternoon|evening|night|noon|next|.*\\d.*|\(Hearing.number))$"
    // Puts other words where she said these, the last place first, and has everything read again
    private mutating func replace(_ old: String, _ new: String, dry: Bool, exact: Bool) -> Bool {
        func words(_ s: String) -> [String] { s.split(separator: " ").map(String.init) }
        func low(_ s: String) -> String { s.trimmingCharacters(in: .punctuationCharacters).lowercased() }
        let x = words(bare(old)).map(low), y = words(bare(new)); guard !x.isEmpty, !y.isEmpty, x != y.map(low) else { return false }
        let key = Hearing.sound(x.joined()), loose = !exact && key.count > 2 && x.joined().count > 4 && !x.contains { Pattern.find(Orders.counted, in: $0) != nil }
        var best: (line: Int, at: Int, n: Int, far: Double)?
        for i in stride(from: at - 1, through: 0, by: -1) where !lines[i].hasPrefix("\u{E000}") && Pattern.find(Orders.replaceSkipPat, in: lines[i]) == nil {
            let w = words(lines[i]), l = w.map(low)
            let countedFlags = loose ? l.map { Pattern.find(Orders.counted, in: $0) != nil } : []
            for n in Set([x.count, x.count - 1, x.count + 1]).filter({ $0 > 0 && $0 <= w.count && ($0 == x.count || loose) }).sorted(by: { abs($0 - x.count) < abs($1 - x.count) }) {
                for j in stride(from: w.count - n, through: 0, by: -1) {
                    let part = l[j..<(j + n)], far: Double
                    if part.elementsEqual(x) { far = 0 } else if loose, !countedFlags[j..<(j + n)].contains(true) { let text = part.joined(); if text.count > 4 { let s = Hearing.sound(text); far = s.count > 2 ? Hearing.apart(s, key) + 0.01 : 1 } else { continue } } else { continue }
                    if far <= 0.31, far < best?.far ?? 1 { best = (i, j, n, far) }
                }
            }
        }
        guard let b = best else { return false }; if dry { return true }
        var w = words(lines[b.line]); let heard = Array(w[b.at..<(b.at + b.n)]), tail = String(heard.last!.reversed().prefix { ".,;:!?".contains($0) }.reversed()); let next = w.indices.contains(b.at + b.n) && tail.isEmpty ? w[b.at + b.n] : nil
        let was = lines[b.line], put = y.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " .,;:"))
        w.replaceSubrange(b.at..<(b.at + b.n), with: [(b.at == 0 ? put.raised : put) + tail]); lines[b.line] = w.joined(separator: " ")
        let learned = learn(heard.map(low), y.map { $0.trimmingCharacters(in: .punctuationCharacters) }, next.map(low))
        edits.append(Edit(line: b.line, was: was, told: "Changed \u{201C}\(heard.map(low).joined(separator: " "))\u{201D} to \u{201C}\(put)\u{201D}", lessons: learned)); sign = edits.count - 1; again = true; return true
    }
    // Colors and words of her trade are heard well, and what sounds like them is another thing: "hypertension" and "hypotension"
    private static let meant = Pattern.words("black|white|blue|red|green|yellow|pink|purple|violet|orange|brown|gr[ae]y|gold|silver|beige|\\w+(?:tension|itis|emia|osis|pnea|cardia|algia|uria|ectomy|otomy|ostomy|ology|opathy|plegia|lysis|oscopy|edema)|hypo\\w+|hyper\\w+|infections?|injections?|abortion|adoption|asthma|edema|anemia|diabetes|cancer|stroke|fever|pain|heart|lungs?|kidneys?|liver|brain|blood|bones?|burns?|birth|breath|breathing|skin|muscles?|nerves?|veins?|arter(?:y|ies)|wounds?|fractures?|shock|pulse|sounds|dressing|medications?|insulin|oxygen|catheter|syringes?|needles?")
    // What sounded alike was misheard. The rest is a change of mind, and so is a word the app knows well.
    private mutating func learn(_ old: [String], _ new: [String], _ next: String?) -> [Vocabulary.Lesson] {
        let words = vocab ?? Vocabulary(state.sorter.terms); vocab = words
        // In capitals, so it shows when the vocabulary has put its own in their place
        func known(_ s: String) -> Bool { if Pattern.find(Orders.meant, in: s) != nil || Hearing.isPlain(s) { return true }; let up = s.uppercased(), t = words.read(up.split(separator: " ").map { Word(text: String($0), sure: 0.95) }); return t != up && Vocabulary.letters(t) == Vocabulary.letters(s) || Pattern.find("^(?:\(Sorter.Kind.any)|\(Pattern.any(state.sorter.terms.flatMap(\.subjects).flatMap { [$0.name] + $0.short } + ["-"])))$", in: s) != nil }
        func pair(_ a: ArraySlice<String>, _ b: ArraySlice<String>) -> Vocabulary.Lesson? {
            let (h, m) = (a.joined(separator: " "), b.joined(separator: " ")); if (a + b).contains(where: { Pattern.find(Orders.counted, in: $0) != nil }) { return nil }
            return h == m.lowercased() || known(h) || Hearing.apart(Hearing.sound(h), Hearing.sound(m)) > 0.45 ? nil : Vocabulary.Lesson(heard: h, meant: m)
        }
        if known(old.joined(separator: " ")) { return [] }
        guard old.count == new.count else { return max(old.count, new.count) < 4 ? pair(old[...], new[...]).map { [$0] } ?? [] : [] }
        let a = old + [next].compactMap { $0 }, b = new + [next].compactMap { $0 }; var out: [Vocabulary.Lesson] = [], i = 0
        while i < old.count {
            guard old[i] != new[i].lowercased() else { i += 1; continue }; if known(old[i]) { i += 1; continue }
            let r = i + 1 < a.count ? i...(i + 1) : max(i - 1, 0)...i; if let l = pair(a[r], b[r]) { out.append(l) }; i = r.upperBound + 1
        }
        return out
    }
    // Where an order stood that changed the words of another sentence, or one that was undone
    private mutating func mark(_ n: Int) {
        guard edits.indices.contains(n) else { count += 1; pause(); told = "Went one step back"; return }
        let e = edits[n], turn = turns[e.line], m = state.sorter.made.last { $0.turn == turn || $0.touched == turn }; step(m.map { .made($0.id) }, edit: n); state.now = m.map { .made($0.id) } ?? state.now; told = e.told; lessons += e.lessons
        // The next "it" is about this one
        if let m, let i = state.sorter.made.firstIndex(where: { $0.id == m.id }) { state.sorter.made[i].touched = state.sorter.turn }
    }
    private mutating func revert(_ n: Int) {
        lines[edits[n].line] = edits[n].was; if let i = lines.firstIndex(of: "\u{E000}\(n)") { lines[i] = "\u{E000}-1" }; sign = -1; again = true
    }

    // MARK: Taking it back

    private mutating func back() {
        // After a question nothing has happened yet
        if asking { count += 1; pause(); told = "Nothing was changed"; return }
        // What she threw away by hand is not there to be taken back
        while let s = steps.last, s.said, case let all = changes(state, s.was), !all.isEmpty, all.allSatisfy({ if case .made(let id) = $0 { thrown.contains(id) } else { false } }) { steps.removeLast(); state = s.was }
        guard let s = steps.last else { pause(); told = "Nothing to undo"; return }
        if let n = s.edit { return revert(n) }
        let now = state
        // Of several said in one sentence only the last goes
        if s.said, state.sorter.made.count > s.was.sorter.made.count + 1 { state.sorter.erase(state.sorter.made.count - 1); state.now = state.sorter.made.last.map { .made($0.id) } }
        else { steps.removeLast(); state = s.was; undone = undone.filter { $0.value.upperBound < steps.count } }
        if let k = s.key ?? changes(now, state).first { state.now = value(state, k) == nil ? state.now : k }
        state.sorter.said.fixing = false; state.after = true; count += 1; asks = ""; told = "Went one step back"
    }
    private func value(_ s: State, _ k: Key) -> Value? {
        switch k {
        case .made(let id): s.sorter.made.first { $0.id == id }.map { .made(plain($0)) }
        case .work(let id): s.erased.contains(id) ? nil : (s.changed[id] ?? (list + planner).first { $0.id == id }).map { .work($0) }
        }
    }
    private func changes(_ a: State, _ b: State) -> [Key] { keys([a, b]).filter { value(a, $0) != value(b, $0) } }
    private func keys(_ all: [State]) -> [Key] { var seen: Set<Key> = []; return all.flatMap { s in s.sorter.made.map { .made($0.id) } + s.changed.keys.map { .work($0) } + s.erased.map { .work($0) } }.filter { seen.insert($0).inserted } }

    // "Undo the Funda quiz" takes back its last change, "bring back the Funda quiz" only a deletion if there was one
    private mutating func restore(_ words: String, bring: Bool, sure: Bool, dry: Bool) -> Bool {
        if case .one(let a)? = hits(words), a.allSatisfy({ isNoted(words, $0.c.work) }) { return false }
        let here = pool(); var gone: Pool = []
        for s in steps.reversed() {
            for k in keys([s.was]) + (list + planner).map({ .work($0.id) }) where value(state, k) == nil && !gone.contains(where: { $0.key == k }) && !here.contains(where: { $0.key == k || k == .made($0.made.first ?? -1) }) {
                guard let v = value(s.was, k) else { continue }
                switch v { case .made(let m): gone.append((Candidate(aim: .made(1000 + gone.count), work: s.was.sorter.work(m), spoken: -1), k, [])); case .work(let w): gone.append((Candidate(aim: .listed(w.id), work: w, spoken: -1), k, [])) }
            }
        }
        // Those that waited to be deleted before she spoke
        let waiting = (list + planner).filter { start.erased.contains($0.id) && state.erased.contains($0.id) }
        for w in waiting where !gone.contains(where: { $0.key == .work(w.id) }) { gone.append((Candidate(aim: .listed(w.id), work: w, spoken: -1), .work(w.id), [])) }
        var fits: Pool = []; for f in [hits(words, gone), hits(words, here)] { switch f { case .one(let a)?, .several(let a)?: if !bring || fits.isEmpty { fits += a }; case nil: break } }
        // The latest step that changed one of them
        for n in steps.indices.reversed() {
            for x in fits {
                if let e = steps[n].edit { if steps[n].key == x.key { if !dry { revert(e) } else { state.now = x.key }; return true }; continue }
                let was = value(steps[n].was, x.key); if was == value(state, x.key) || bring && was == nil { continue }
                // An undo of an undo would only go back and forth
                if undone[x.key]?.contains(n) ?? false { continue }
                if dry { state.now = x.key; return true }
                let from = steps[n].was; step(x.key); put(x, was, from); undone[x.key] = n...(steps.count - 1)
                state.now = was == nil ? nil : x.key; told = (was == nil ? "Took back " : "Brought back ") + name(x.c.work); return true
            }
        }
        for x in fits { if case .work(let id) = x.key, state.erased.contains(id) { if dry { state.now = x.key } else { step(x.key); state.erased.remove(id); state.returned.insert(id); state.now = x.key; told = "Brought back \(name(x.c.work))" }; return true } }
        guard sure, !bring || !gone.isEmpty || fits.isEmpty && Pattern.find("\\d|\\b(?:\(Hearing.weekday)|tomorrow|today)\\b", in: words) == nil else { return false }
        if !dry { if fits.isEmpty { miss(words) } else { pause(); told = "Nothing to undo there" } }; return true
    }
    private var undone: [Key: ClosedRange<Int>] = [:]
    private mutating func put(_ x: Pool.Element, _ was: Value?, _ from: State) {
        switch (x.key, was) {
        case (.made(let id), nil): drop([id])
        case (.made(let id), .made(var m)?):
            m.turn = state.sorter.turn; m.touched = m.turn
            if let i = state.sorter.made.firstIndex(where: { $0.id == id }) { state.sorter.made[i] = m; return }
            // Back between the ones it stood between
            let order = from.sorter.made.map(\.id), front = Set(order.prefix { $0 != id }), i = state.sorter.made.lastIndex { front.contains($0.id) }.map { $0 + 1 } ?? 0; state.sorter.insert(m, at: i)
        case (.work(let id), .work(let w)?): state.erased.remove(id); state.changed[id] = from.changed[id] == nil ? nil : w; state.spoken[id] = state.sorter.turn; drop(x.made)
        default: break
        }
    }

    // MARK: What came of it

    func write(_ r: inout Ramble) {
        for m in state.sorter.made { let w = state.sorter.work(m); if !w.title.isEmpty { r.works.append(w); r.numbers.append(m.id); if m.moved { r.moved.insert(w.id) }; if state.now == .made(m.id) { r.now = w.id } } }
        if case .work(let id)? = state.now { r.now = id }
        let all = Dictionary((list + planner).map { ($0.id, $0) }) { a, _ in a }
        // One that came back is named even if nothing about it has changed, so its mark can go
        r.changed = (list + planner).compactMap { w in let now = state.changed[w.id] ?? w; return now != all[w.id] || state.returned.contains(w.id) ? now : nil }; r.erased = state.erased
        r.left = state.sorter.left; r.told = told; r.asks = asks; if let asked, !asks.isEmpty { r.pending = lines[asked.line] + "." }; r.orders = count; r.lessons = lessons; if open { r.adds = false }
    }
}
