import Foundation

// One deadline an order can be about: said just now, waiting on the list since before, or in the planner
enum Aim: Equatable { case made(Int), listed(UUID), planned(UUID) }
enum Found: Equatable { case none, one(Aim), all([Aim]), several([Aim]) }
// In the order she sees them, the new ones first. Spoken is the sentence it was last mentioned in, or -1.
struct Candidate { let aim: Aim, work: Work, spoken: Int }

// Which one she means with these words, for example "the Funda quiz" or "the last one"
// Without notes a word that stands only in a note names nothing: "remove the stethoscope" is not about the retdem she brings it to
func find(_ words: String, among all: [Candidate], turn: Int, sorter: Sorter, notes: Bool = true) -> Found { Reference(all: all, turn: turn, sorter: sorter, notes: notes).find(words) }

func namesDeadline(_ words: String, in sorter: Sorter) -> Bool {
    let facts = Reference.Facts(words, sorter)
    return facts.p.kind != nil || !facts.own.isEmpty
}

private struct Reference {
    let all: [Candidate], turn: Int, sorter: Sorter, notes: Bool
    private var fresh: [Candidate] { all.filter { !$0.planned } }
    private var planned: [Candidate] { all.filter(\.planned) }

    func find(_ words: String) -> Found {
        let t = words.lowercased().replacingOccurrences(of: "\u{2019}", with: "'").trimmingCharacters(in: CharacterSet(charactersIn: " .,;:!?"))
        // "Everything except the quiz"
        if let m = Pattern.find("^(.*\\b(?:all|every\\w*|lahat)\\b.*?),?\\s+(?:except(?: for)?|but(?: not)?|other than|besides|apart from|aside from)\\s+(.+)$", in: t) {
            let out = find(m.parts[2]), keep = out.aims, rest = find(m.parts[1]).aims.filter { !keep.contains($0) }
            switch out { case .none, .several: return out; default: return rest.isEmpty ? .none : .all(rest) }
        }
        let parts = Pattern.swap("\\s*,\\s*(?:and\\s+)?|\\s+(?:and|tsaka|saka|pati)\\s+", "\n", in: t).components(separatedBy: "\n").filter { !$0.isEmpty }
        // "The first and the last one"
        if parts.count > 1, parts.filter({ Place($0) != nil }).count > 1 { return each(parts) }
        // The recognizer's "on the 2nd" was "the second" or a date. If both are there she has to say which.
        if let m = Pattern.find("^(?:on )?the (\\d{1,2})(?:st|nd|rd|th)$", in: t), let n = Int(m.parts[1]) {
            let day = named(t, nil), place = named("", .one(n - 1)); return day == .none || day == place ? place : place == .none ? day : .several(day.aims + place.aims.filter { !day.aims.contains($0) })
        }
        let place = Place(t), found = named(place?.rest ?? t, place?.at, literal: place?.word ?? "")
        return found == .none && parts.count > 1 ? each(parts) : found
    }
    private func each(_ parts: [String]) -> Found {
        var out: [Aim] = []
        for p in parts { let f = find(p); switch f { case .none, .several: return f; default: out += f.aims.filter { !out.contains($0) } } }
        return out.count == 1 ? .one(out[0]) : .all(out)
    }

    // MARK: A place in the list

    struct Place {
        enum At { case one(Int), last(Int), firsts(Int), lasts(Int) }
        let at: At, word: String, rest: String
        init?(_ t: String) {
            let not = "(?! (?:(?:of )?(?:\(Hearing.month)|the month)|weeks?|weekend|months?|days?|night|minute|year|sem(?:ester)?|\(Hearing.weekday)|\(Speech.chapter))\\b)"
            let ones = "ones?|deadlines?|tasks?|reminders?|items?|entry|to|\(Sorter.Kind.any)", places = Hearing.places.prefix(10)
            func hit(_ p: String) -> (parts: [String], rest: String)? { Pattern.find(Pattern.words(p), in: t).map { m in (m.parts, t.replacingCharacters(in: m.at, with: " ")) } }
            func number(_ s: String) -> Int? { Hearing.figure(s) ?? places.firstIndex { Pattern.find("^(?:\($0))$", in: s) != nil }.map { $0 + 1 } ?? Int(s.prefix { $0.isNumber }) }
            let nth = "\(places.joined(separator: "|"))|\\d{1,2}(?:st|nd|rd|th)(?= (?:\(ones))\\b)"
            if let m = hit("(first|last|latest) (\(Hearing.number))\(not)"), let n = Hearing.figure(m.parts[2]), n > 0, m.parts[2] != "one" { at = m.parts[1] == "first" ? .firsts(n) : .lasts(n); word = m.parts[0]; rest = m.rest }
            else if let m = hit("(\(nth)) (?:to |from )?(?:the )?last"), let n = number(m.parts[1]) { at = .last(n - 1); word = m.parts[0]; rest = m.rest }
            else if let m = hit("(?:number|no\\.|#) ?(\(Hearing.number))") ?? Pattern.find("#(\\d+)", in: t).map({ m in (m.parts, t.replacingCharacters(in: m.at, with: " ")) }), let n = Hearing.figure(m.parts[1]) { at = .one(n - 1); word = m.parts[1]; rest = m.rest }
            else if let m = hit("(\(nth))\(not)"), let n = number(m.parts[1]) { at = .one(n - 1); word = m.parts[1]; rest = m.rest }
            else if let m = hit("(?:last|latest|newest)\(not)") { at = .last(0); word = m.parts[0]; rest = m.rest }
            else { return nil }
        }
        static func pick(_ a: [Candidate], _ at: At) -> Found {
            switch at {
            case .one(let n): return a.indices.contains(n) ? .one(a[n].aim) : .none
            case .last(let n): return a.indices.contains(a.count - 1 - n) ? .one(a[a.count - 1 - n].aim) : .none
            case .firsts(let n): return a.count < n ? .none : .all(a.prefix(n).map(\.aim))
            case .lasts(let n): return a.count < n ? .none : .all(a.suffix(n).map(\.aim))
            }
        }
    }

    // MARK: What she names

    private static let empty = "ones?|tasks?|reminders?|deadlines?|the|my|our|your|her|an?|and|or|of|for|in|on|at|to|by|from|with|about|is|are|was|were|it|its|it's|that|that's|this|these|those|them|they|all|both|every|everything|each|other|same|things?|stuff|items?|entry|entries|due|please|new|two|list|planner|subject|class|i|we|you|have|just|now|also|too|yung|'yung|iyong|ang|ng|na|sa|lang|po|lahat|pareho|which|what"
    private static func has(_ p: String, _ s: String) -> Bool { Pattern.find(Pattern.words(p), in: s) != nil }

    private func named(_ said: String, _ place: Place.At?, literal: String = "") -> Found {
        let t = Pattern.swap("\\b(?:that |which )?(?:i|you) (?:have )?(?:just )?(?:said|added|mentioned|made)(?: just now)?\\b", " that ", in: said)
        let both = Reference.has("both|pareho", t), every = Reference.has("all|every|everything|each|lahat", t), other = Reference.has("other", t), those = Reference.has("them|those|these", t)
        let points = Pattern.find("^\\s*(?:it|this|that|the same)\\b", in: t) != nil || Reference.has("that", t) && t != said
        let facts = Facts(t, sorter)
        // Every fact has to fit. A type that only nearly fits waits until the planner was looked through as well.
        // In `named`, check `fresh` and `planned` at most once per candidate when `near == true` retries
        var found: [(Candidate, Fit)] = []
        var cachedFits: [Int: Fit?] = [:]
        func fits(_ indices: [Int], near: Bool) -> [(Candidate, Fit)] {
            var out: [(Candidate, Fit)] = []
            for idx in indices {
                let c = all[idx]
                let fit: Fit?
                if let known = cachedFits[idx] { fit = known }
                else { let computed = facts.fit(c.work, notes: notes); cachedFits[idx] = computed; fit = computed }
                if let fit, near || fit.kind > 1 { out.append((c, fit)) }
            }
            return out
        }
        let freshIdx = all.indices.filter { !all[$0].planned }, plannedIdx = all.indices.filter { all[$0].planned }
        for near in [false, true] { for tier in [freshIdx, plannedIdx] where found.isEmpty { found = fits(tier, near: near) } }
        // "Both quizzes", and one of them is in the planner
        if both, found.count == 1 { let wide = fits(Array(all.indices), near: false); if wide.count == 2 { found = wide } }
        func best(_ level: (Fit) -> Int) { let top = found.map { level($0.1) }.max(); found = found.filter { level($0.1) == top } }
        best(\.kind); best(\.day); if !every && !both { best(\.words) }
        var a = found.map(\.0); guard !a.isEmpty else { return .none }
        let spoken = a.map(\.spoken).max()!, latest = a.filter { $0.spoken == spoken && spoken >= 0 }
        if other, a.count > 1, !latest.isEmpty { a.removeAll { $0.spoken == spoken } }
        if let place {
            // "The last test" may be what it is called
            let called = a.filter { c in !literal.isEmpty && Reference.has(NSRegularExpression.escapedPattern(for: literal), c.work.title) && !facts.isEmpty }
            return called.count == 1 ? .one(called[0].aim) : Place.pick(a, place)
        }
        let some = Found.several(a.map(\.aim))
        if both { return a.count == 2 ? .all(a.map(\.aim)) : a.count == 1 ? .one(a[0].aim) : recent(a).count == 2 ? .all(recent(a).map(\.aim)) : some }
        if every { return .all(a.map(\.aim)) }
        if facts.isEmpty, !other {
            // "It" is what was spoken of last, in the planner as well
            let top = all.map(\.spoken).max()!, last = all.filter { $0.spoken == top && top >= 0 }.map(\.aim)
            if those { return last.isEmpty ? .none : .all(last) }
            if !points { return .none }
            if !last.isEmpty { return last.count == 1 ? .one(last[0]) : .several(last) }
        }
        if a.count == 1 { return .one(a[0].aim) }
        if facts.plural || those { return .all(a.map(\.aim)) }
        if points, latest.count == 1 { return .one(latest[0].aim) }
        return !facts.isEmpty && recent(a).count == 1 ? .one(recent(a)[0].aim) : some
    }
    // Spoken of in this sentence or the two before it
    private func recent(_ a: [Candidate]) -> [Candidate] { a.filter { $0.spoken >= 0 && turn - $0.spoken <= 2 } }

    // How well one fits. The type: 3 is the one she said, 2 is of that type but called something else, 1 is near it. The day: 2 is that date, 1 only that weekday. Her words: 2 in the title, 1 in the note.
    struct Fit { var kind = 3, day = 2, words = 2 }

    // Thread-safe subject token index cached per [Term]
    private final class SubjectIndex: @unchecked Sendable {
        let callsByName: [String: String]
        let callsTokensByName: [String: [String]]
        let uniqueNamesByName: [String: [String]]
        private static let lock = NSLock()
        private static var cache: [([Term], SubjectIndex)] = []
        private static let maxCached = 8
        private static let generic: Set<String> = ["nursing", "nurse", "health", "care", "and", "the"]

        static func get(_ terms: [Term]) -> SubjectIndex {
            lock.lock()
            if let hit = cache.first(where: { $0.0 == terms }) {
                lock.unlock()
                return hit.1
            }
            lock.unlock()
            let built = SubjectIndex(terms)
            lock.lock()
            if !cache.contains(where: { $0.0 == terms }) {
                cache.append((terms, built))
                if cache.count > maxCached { cache.removeFirst(cache.count - maxCached) }
            }
            lock.unlock()
            return built
        }

        private init(_ terms: [Term]) {
            let allSubjects = terms.flatMap(\.subjects)
            let names = Set(allSubjects.map(\.name))
            var nameTokens: [String: [String]] = [:]
            var shortsByName: [String: [String]] = [:]
            for s in allSubjects {
                if nameTokens[s.name] == nil { nameTokens[s.name] = Facts.tokens(s.name) }
                shortsByName[s.name, default: []].append(contentsOf: s.short)
            }
            var callsMap: [String: String] = [:]
            var callsTokMap: [String: [String]] = [:]
            var uniqueMap: [String: [String]] = [:]
            for name in names {
                let c = ([name] + (shortsByName[name] ?? [])).joined(separator: " ")
                let mine = Facts.tokens(c)
                var others: Set<String> = []
                for other in names where other != name {
                    if let toks = nameTokens[other] { others.formUnion(toks) }
                }
                callsMap[name] = c
                callsTokMap[name] = mine
                uniqueMap[name] = mine.filter { $0.count > 2 && !SubjectIndex.generic.contains($0) && !others.contains($0) }
            }
            callsByName = callsMap
            callsTokensByName = callsTokMap
            uniqueNamesByName = uniqueMap
        }
    }

    struct Facts {
        let p: Sorter.Piece, terms: [Term], own: [String], thing: [String], plural: Bool, weekday: Bool, half: Bool, high: Bool, said: [String]
        private let index: SubjectIndex
        private static let weekdayPattern = Pattern.words(Hearing.weekday)
        private static let weekdayBlockPattern = Pattern.words("next|this|susunod|\(Hearing.month)")
        private static let halfPattern = "\\d ?[ap]m\\b|morning|umaga|afternoon|hapon|evening|gabi|night|noon"
        private static let emptyPattern = Pattern.words(Reference.empty)
        private static let seasons = ["midterm", "prelim", "final"]
        var isEmpty: Bool { p.course == nil && p.part.isEmpty && p.kind == nil && !p.says && own.isEmpty }

        init(_ t: String, _ sorter: Sorter) {
            // What the sentence before left open is not about these words
            var s = sorter; let before = s.said.before; s.said = Sorter.Said(); s.said.before = before
            var p = Sorter.Piece(t, ""); _ = s.understand(&p); self.p = p; terms = sorter.terms; index = SubjectIndex.get(sorter.terms)
            thing = Facts.tokens(p.word); var rest = Facts.tokens([p.rest, p.topic, p.note].joined(separator: " "), withoutPattern: Facts.emptyPattern)
            for w in thing { if let i = rest.firstIndex(of: w) { rest.remove(at: i) } }
            own = rest; said = Facts.tokens(t)
            plural = !p.others.isEmpty || Reference.has("ones", t) || p.plural && !Reference.has("midterms|prelims|finals", p.word)
            weekday = Pattern.find(Facts.weekdayPattern, in: t) != nil && Pattern.find(Facts.weekdayBlockPattern, in: t) == nil
            half = Pattern.find(Facts.halfPattern, in: t) != nil; high = Reference.has("high", t)
        }

        func fit(_ work: Work, notes: Bool) -> Fit? {
            var f = Fit()
            // Check cheap exact/date/time/priority/status guards before tokenizing work.title
            if p.dated { guard let level = day(work) else { return nil }; f.day = level }
            if !p.priority.isEmpty, work.priority != p.priority, high || p.priority != "High" || work.priority != "Very High" { return nil }
            if !p.status.isEmpty, work.status != p.status { return nil }
            if !p.time.isEmpty { var x = Work(title: "", subject: ""); x.time = p.time; guard !work.time.isEmpty, work.clock < 1440, x.clock == work.clock || !half && x.clock % 720 == work.clock % 720 else { return nil } }
            var titleTokens: [String]? = nil
            func getTitle() -> [String] { if let t = titleTokens { return t }; let t = Facts.tokens(work.title); titleTokens = t; return t }
            if let c = p.course, work.subject != c.name && !p.others.contains(where: { $0.0.name == work.subject }) {
                // "The communication retdem" may be called that, in another subject
                let names = callsTokens(c.name), title = getTitle()
                guard said.contains(where: { s in s.count > 3 && title.contains(s) && names.contains { $0.hasPrefix(s) } }) else { return nil }
                f.words = 1
            }
            if !p.part.isEmpty, work.part != p.part, work.type != p.part, !getTitle().contains(p.part.lowercased()) { return nil }
            let noteText = notes ? work.note : ""
            if let k = p.kind { guard let level = kind(k, work, getTitle(), noteText: noteText) else { return nil }; f.kind = level }
            if !own.isEmpty {
                // Her names for subjects were put right before, so here they count by letter. Sound would make "dressing" a word of "Nursing".
                let title = getTitle()
                let front = names(work.subject) + Facts.tokens("\(work.part) \(work.type)")
                var noteTokens: [String]? = nil
                for i in own.indices where !front.contains(own[i]) && !heard(i, title) {
                    let nt = noteTokens ?? Facts.tokens(noteText)
                    noteTokens = nt
                    guard heard(i, nt) else { return nil }
                    f.words = 1
                }
            }
            return f
        }
        // The words that name a subject: those no other has. "Nursing" and "health" only count beside its name.
        private func names(_ name: String) -> [String] {
            if p.course?.name == name { return callsTokens(name) }
            if let cached = index.uniqueNamesByName[name] { return cached }
            return []
        }
        private func callsTokens(_ name: String) -> [String] {
            if let cached = index.callsTokensByName[name] { return cached }
            return Facts.tokens(name)
        }

        private func kind(_ k: Sorter.Kind, _ w: Work, _ title: [String], noteText: String) -> Int? {
            let called = !thing.isEmpty && thing.allSatisfy { x in title.contains { Facts.near(x, $0) } }
            // A paper or a form is only one that is called so
            if k.name == .thing { return called ? 3 : thing.allSatisfy({ x in Facts.tokens(noteText).contains(x) }) ? 1 : nil }
            let exams = ["Exam", "Test"]
            guard k.name == .kept, exams.contains(w.type) else { return w.type == k.type ? 3 : called ? 1 : nil }
            // "The midterm" is not the final
            func season(_ t: [String]) -> String? { t.lazy.compactMap { w in Facts.seasons.first { w.hasPrefix($0) } }.first }
            if let a = season(thing), let b = season(title), a != b { return nil }
            if w.type != k.type { return 1 }
            guard let other = Sorter.kind(of: w.title), other.type == w.type else { return 3 }
            let word = thing.joined(separator: " "), its = Facts.tokens(other.word).joined(separator: " ")
            return exams.contains(word.capitalized) || its.contains(word) ? 3 : 2
        }
        private func day(_ w: Work) -> Int? {
            if let d = p.due {
                guard let due = w.due else { return nil }
                return cal.isDate(due, inSameDayAs: d) ? 2 : weekday && cal.component(.weekday, from: due) == cal.component(.weekday, from: d) ? 1 : nil
            }
            if w.loose == p.loose { return 2 }
            guard let due = w.due else { return nil }
            if p.loose.hasPrefix("Week of ") { return p.loose == "Week of \(due.adding(-((cal.component(.weekday, from: due) + 5) % 7)).says("MMMM d"))" ? 2 : nil }
            return p.loose.hasPrefix("Around ") && p.loose.hasSuffix(due.says("MMMM yyyy")) ? 2 : nil
        }

        // MARK: Words by sound

        // One of her own words, alone or run together with the next: "hand washing"
        private func heard(_ i: Int, _ words: [String]) -> Bool {
            if words.contains(where: { Facts.near(own[i], $0) }) { return true }
            for j in [i, i + 1] where j > 0 && j < own.count && words.contains(own[j - 1] + own[j]) { return true }
            return zip(words, words.dropFirst()).contains { $0 + $1 == own[i] }
        }
        // Under four letters only the same word will do. Few consonants are soon alike, so there the letters have to agree as well.
        static func near(_ a: String, _ b: String) -> Bool {
            if a == b { return true }; guard a.count > 3, b.count > 3, a.allSatisfy(\.isLetter), b.allSatisfy(\.isLetter) else { return false }
            let x = Hearing.sound(a), y = Hearing.sound(b); return Hearing.apart(x, y) <= 0.3 && (min(x.count, y.count) > 2 || Hearing.apart(a, b) <= 0.34)
        }
        // In small letters and in the singular
        static func tokens(_ s: String, without p: String = "") -> [String] {
            tokens(s, withoutPattern: p.isEmpty ? "" : Pattern.words(p))
        }
        static func tokens(_ s: String, withoutPattern p: String) -> [String] {
            let t = s.lowercased(), kept = p.isEmpty ? t : Pattern.swap(p, " ", in: t)
            return kept.split { !$0.isLetter && !$0.isNumber }.map(String.init).map { w in
                w.hasSuffix("zzes") ? String(w.dropLast(3)) : w.count > 4 && w.hasSuffix("ies") ? w.dropLast(3) + "y" : w.count > 3 && w.hasSuffix("s") && !w.hasSuffix("ss") ? String(w.dropLast()) : w
            }
        }
    }
}

private extension Candidate { var planned: Bool { if case .planned = aim { return true }; return false } }
private extension Found { var aims: [Aim] { switch self { case .none: return []; case .one(let a): return [a]; case .all(let a), .several(let a): return a } } }
