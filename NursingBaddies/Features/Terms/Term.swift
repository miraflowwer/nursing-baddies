import SwiftUI

// A semester and its subjects. Work belongs to one semester; whether it stands under Today never depends on which.
struct Term: Identifiable, Codable, Equatable {
    // Year and part in one number that sorts by time: 12 is 1st Year, 2nd Semester
    var id: Int; var subjects: [Subject]
    var year: Int { id / 10 }
    var part: Int { id % 10 }
    var name: String { Term.name(id) }
    static let years = 1...6, parts = 1...3
    static func valid(_ id: Int) -> Bool { years.contains(id / 10) && parts.contains(id % 10) }
    static func name(_ id: Int) -> String { "\(yearName(id / 10)), \(partName(id))" }
    static func yearName(_ y: Int) -> String { "\(y)\(y == 1 ? "st" : y == 2 ? "nd" : y == 3 ? "rd" : "th") Year" }
    // Under its year a semester needs no more than this
    static func partName(_ id: Int) -> String { ["1st Semester", "2nd Semester", "Summer"][id % 10 - 1] }
    // The semester after this one. Summer is chosen by hand, because not every year has one.
    static func after(_ id: Int) -> Int { id % 10 == 1 ? id + 1 : min(id / 10 + 1, years.upperBound) * 10 + 1 }

    static let standard = [
        Term(id: 11, subjects: ["ANAPHY", "ART APP", "BIOCHEM", "LOGIC", "MMW", "PATHFIT", "TFN", "U-SELF"].map { Subject($0) }),
        Term(id: 12, subjects: [
            Subject("Health Assessment", short: ["assessment"]), Subject("Fundamentals of Nursing", short: ["fundamentals", "funda"]), Subject("Pathfit"),
            Subject("Health Economics", short: ["health econ", "econ"]), Subject("Health Education", short: ["health ed", "healthed"]),
            Subject("Purposive Communication", short: ["purposive", "pcom"]), Subject("Ethics"), Subject("Micropara", short: ["micro"]),
        ]),
    ]
    // Every item keeps a semester and a subject to stand under, whatever file it came from
    static func complete(_ terms: [Term], for items: [Work]) -> [Term] {
        var all = terms
        var termIdx: [Int: Int] = [:]
        termIdx.reserveCapacity(terms.count + 2)
        for i in all.indices where termIdx[all[i].id] == nil { termIdx[all[i].id] = i }
        var seenSubjects: [Int: Set<String>] = [:]
        for w in items {
            let t: Int
            if let existing = termIdx[w.term] {
                t = existing
            } else {
                t = all.count
                termIdx[w.term] = t
                all.append(Term(id: w.term, subjects: []))
            }
            if !w.subject.isEmpty {
                if seenSubjects[w.term] == nil {
                    seenSubjects[w.term] = Set(all[t].subjects.map(\.name))
                }
                if seenSubjects[w.term]!.insert(w.subject).inserted {
                    all[t].subjects.append(Subject(w.subject))
                }
            }
        }
        return all.sorted { $0.id < $1.id }
    }
}

struct Subject: Identifiable, Codable, Equatable {
    // Short names are not shown anywhere, but keep working when she types them
    var name: String, short: [String]
    var id: String { name }
    init(_ name: String, short: [String]? = nil) { self.name = name; self.short = short ?? Subject.initials(name) }
    static let parts = ["LEC", "RLE", "Lab"]
    // "Maternal and Child Nursing" can be typed as "mcn"
    static func initials(_ name: String) -> [String] {
        let w = name.split(whereSeparator: { !$0.isLetter }).filter { !["and", "of", "the", "in", "for", "to", "with"].contains($0.lowercased()) }
        return w.count > 2 ? [w.map { $0.prefix(1).lowercased() }.joined()] : []
    }
}

extension Store {
    // Nursing takes four years. Further ones have a place once she is in them.
    static let course = 4
    var newest: Int { terms.last?.id ?? 11 }
    var years: ClosedRange<Int> { 1...max(Store.course, (shelves.last?.id ?? 11) / 10, shownYear) }
    // What is unfolded says which year it belongs to, so going to a deadline shows its year
    var unfoldedYear: Int? { switch unfolded { case .subject(_, let t), .semester(let t), .adding(let t), .next(let t): t / 10; default: nil } }
    var shownYear: Int { unfoldedYear ?? year ?? newest / 10 }
    // Her semesters, and a place for work whose semester or subject went away while it waited
    var shelves: [Term] {
        let curTerms = terms, curItems = items, curBatch = batch
        let key = (termsVersion, itemsVersion, batchVersion)
        if let hit = shelvesCache.withLock({ $0.flatMap { $0.key == key ? $0.value : nil } }) { return hit }
        let value = Term.complete(curTerms, for: curItems + curBatch)
        shelvesCache.withLock {
            if termsVersion == key.0 && itemsVersion == key.1 && batchVersion == key.2 {
                $0 = (key, value)
            }
        }
        return value
    }
    func latest(in year: Int) -> Int? { shelves.last { $0.year == year }?.id }
    // The semester whose subjects are listed. Without a choice, the newest of the shown year.
    var semester: Int { switch unfolded { case .subject(_, let t), .semester(let t), .adding(let t): t; default: latest(in: shownYear) ?? newest } }
    func subject(_ name: String, _ term: Int) -> Subject? {
        if let s = terms.first(where: { $0.id == term })?.subjects.first(where: { $0.name == name }) { return s }
        return !name.isEmpty && (items + batch).contains { $0.term == term && $0.subject == name } ? Subject(name) : nil
    }

    // Each returns the reason when it cannot be done
    func begin(_ id: Int, _ names: [String]) -> String? {
        if terms.contains(where: { $0.id == id }) { return "\(Term.name(id)) is already here." }
        var seen: Set<String> = []; let clean = names.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
        arrange("Started \(Term.name(id))") { t, _ in t.append(Term(id: id, subjects: clean.map { Subject($0) })); t.sort { $0.id < $1.id } }
        unfolded = nil; year = id / 10; return nil
    }
    func end(_ id: Int) { guard !holds(id), terms.count > 1 else { return }; year = shownYear; unfolded = nil; arrange("Removed \(Term.name(id))") { t, _ in t.removeAll { $0.id == id } } }
    func addSubject(_ name: String, to id: Int) -> String? {
        let n = name.trimmingCharacters(in: .whitespaces); if n.isEmpty { return nil }
        if let no = clash(n, id) { return no }
        arrange("Added \(n)") { t, _ in
            if let i = t.firstIndex(where: { $0.id == id }) { t[i].subjects.append(Subject(n)) } else { t.append(Term(id: id, subjects: [Subject(n)])); t.sort { $0.id < $1.id } }
        }
        return nil
    }
    func rename(_ old: String, in id: Int, to name: String) -> String? {
        let n = name.trimmingCharacters(in: .whitespaces); if n == old { return nil }
        if n.isEmpty { return "A subject needs a name." }
        if let no = clash(n, id, except: old) { return no }
        arrange("Renamed to \(n)") { t, w in
            if let i = t.firstIndex(where: { $0.id == id }), let s = t[i].subjects.firstIndex(where: { $0.name == old }) {
                // Initials follow the new name; short names she once set stay
                if t[i].subjects[s].short == Subject.initials(old) { t[i].subjects[s].short = Subject.initials(n) }
                t[i].subjects[s].name = n
            }
            for i in w.indices where w[i].term == id && w[i].subject == old { w[i].subject = n }
        }
        renamed.append(Renamed(from: old, to: n, term: id))
        tally.follow(renamed)
        // What waits goes along, also the way she left it while she speaks
        var list = batch; for i in list.indices where list[i].term == id && list[i].subject == old { list[i].subject = n; tally.mine[list[i].id] = list[i] }
        if list != batch { withAnimation(Motion.flow) { batch = list } }
        if unfolded == .subject(old, id) { unfolded = .subject(n, id) }
        return nil
    }
    func removeSubject(_ name: String, from id: Int) {
        guard count(of: name, in: id) == 0 else { return }
        if unfolded == .subject(name, id) { unfold(.subject(name, id)) }
        arrange("Removed \(name)") { t, _ in if let i = t.firstIndex(where: { $0.id == id }) { t[i].subjects.removeAll { $0.name == name } } }
    }
    // What waits on the new list counts too, so its place cannot be taken away
    func count(of name: String, in id: Int) -> Int { Set((items + batch).filter { $0.term == id && $0.subject == name }.map(\.id)).count }
    func holds(_ id: Int) -> Bool { (items + batch).contains { $0.term == id } }
    private func clash(_ n: String, _ id: Int, except: String? = nil) -> String? { shelves.first { $0.id == id }?.subjects.contains { $0.name.lowercased() == n.lowercased() && $0.name != except } == true ? "\(n) is already in this semester." : nil }
}
