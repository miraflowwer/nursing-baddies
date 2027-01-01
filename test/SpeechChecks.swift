import Foundation
import Accelerate

func checkSpeech() {
    struct RNG {
        var s: UInt64
        mutating func next() -> UInt64 { s = s &* 6364136223846793005 &+ 1442695040888963407; return s }
        mutating func int(_ n: Int) -> Int { Int((next() >> 33) % UInt64(max(n, 1))) }
        mutating func of<T>(_ a: [T]) -> T { a[int(a.count)] }
        mutating func unit() -> Float { Float(Double(next() >> 11) / Double(1 << 53)) }
    }
    var rng = RNG(s: 0x5EED_1234_ABCD)

    // 1. Sound ring buffer matches original suffix-based implementation
    let sound = Sound()
    var refLoud: [Float] = [], refLevels: [Float] = []
    var soundOK = true
    for step in 0..<300 {
        if step == 140 {
            sound.clear(); refLoud = []; refLevels = []
            if !sound.recent.levels.isEmpty { soundOK = false }
            continue
        }
        let n = 16 + rng.int(1600)
        let pcm = (0..<n).map { _ in (rng.unit() * 2 - 1) * (step % 5 == 0 ? 0.001 : 0.8) }
        sound.add(pcm)
        let db = 20 * log10(max(vDSP.rootMeanSquare(pcm), 1e-6))
        refLoud = Array((refLoud + [db]).suffix(50))
        let floor = max(refLoud.min()!, -75), top = max(refLoud.max()!, floor + 24)
        refLevels = Array((refLevels + [min(max((db - floor - 6) / (top - floor - 6), 0), 1)]).suffix(Sound.kept))
        let got = sound.recent.levels
        if got.count != refLevels.count || zip(got, refLevels).contains(where: { abs($0 - $1) > 1e-6 }) { soundOK = false; break }
    }
    expect("Sound ring buffer matches reference over 300 chunks", soundOK)

    // 2. Seeded orders() binary search matches unseeded reference over 420 random transcripts
    let today = day(2026, 12, 31)
    let terms = Term.standard
    let clauses = [
        "Ethics reflection paper due January 10.",
        "Funda quiz on Wednesday at 8am.",
        "Health Assessment RLE retdem on January 14.",
        "Pathfit group reporting on January 15.",
        "Micropara long test on January 19.",
        "Change the reflection paper to January 18.",
        "Delete the group reporting.",
        "Undo that.",
        "Delete everything.",
        "Make the Funda quiz high priority.",
        "Move the retdem to January 20.",
        "And a quiz on",
    ]
    var ordersOK = true
    for _ in 0..<420 {
        let count = 1 + rng.int(6)
        let open = rng.int(4) == 0
        var textParts: [String] = []
        for k in 0..<count {
            var c = rng.of(clauses)
            if k == count - 1 && open { c = c.trimmingCharacters(in: CharacterSet(charactersIn: ".")) }
            textParts.append(c)
        }
        let words = textParts.joined(separator: " ").split(separator: " ").map { Word(text: String($0), sure: 0.9) }
        let places = rng.int(3) == 0 && words.count > 4 ? [words.count / 2].filter { $0 > 0 } : []
        func refOrders(from: Int) -> [Int] {
            func lineText(_ to: Int, _ ps: [Int]) -> String {
                var parts: [String] = [], at = from
                for p in ps {
                    let s = words[at..<p].map(\.text).joined(separator: " ")
                    if !s.isEmpty { parts.append(s + (Mark.ends(words[p - 1]) ? "" : ".")) }
                    parts.append("Undo that."); at = p
                }
                parts.append(words[at..<to].map(\.text).joined(separator: " "))
                return parts.filter { !$0.isEmpty }.joined(separator: " ")
            }
            let full = ramble(lineText(words.count, places), today: today, terms: terms, open: open && places.last != words.count)
            guard full.orders > places.count else { return [] }
            var ends = words.indices.filter { $0 >= from && Mark.ends(words[$0]) }.map { $0 + 1 }
            if !open, words.count > from, ends.last != words.count { ends.append(words.count) }
            var found: [Int] = []
            func countAt(_ n: Int) -> Tally.Count {
                let r = ramble(lineText(n, []), today: today, terms: terms)
                return Tally.Count(orders: r.orders, back: r.told == "Went one step back" ? 1 : r.told == "Took back everything" ? .max : 0)
            }
            func look(_ i: Int, _ j: Int, _ less: Int) {
                guard i <= j else { return }; let c = countAt(ends[j]); guard c.orders > less else { return }
                if i < j { let half = (i + j) / 2; look(i, half, less); return look(half + 1, j, countAt(ends[half]).orders) }
                if c.back > 0 { found.removeLast(min(c.back, found.count)) } else { found += Array(repeating: ends[i], count: c.orders - less) }
            }
            look(0, ends.count - 1, 0)
            for p in places { if let i = found.lastIndex(of: p) { found.remove(at: i) } }
            return found
        }
        func seededOrders(from: Int) -> [Int] {
            var cache: [String: Tally.Count] = [:]
            func lineText(_ to: Int, _ ps: [Int]) -> String {
                var parts: [String] = [], at = from
                for p in ps {
                    let s = words[at..<p].map(\.text).joined(separator: " ")
                    if !s.isEmpty { parts.append(s + (Mark.ends(words[p - 1]) ? "" : ".")) }
                    parts.append("Undo that."); at = p
                }
                parts.append(words[at..<to].map(\.text).joined(separator: " "))
                return parts.filter { !$0.isEmpty }.joined(separator: " ")
            }
            let fullText = lineText(words.count, places), isOpen = open && places.last != words.count
            let full = ramble(fullText, today: today, terms: terms, open: isOpen)
            if places.isEmpty && !isOpen {
                cache["\(from) 0 0 0 0 \(fullText)"] = Tally.Count(orders: full.orders, back: full.told == "Went one step back" ? 1 : full.told == "Took back everything" ? .max : 0)
            }
            guard full.orders > places.count else { return [] }
            var ends = words.indices.filter { $0 >= from && Mark.ends(words[$0]) }.map { $0 + 1 }
            if !open, words.count > from, ends.last != words.count { ends.append(words.count) }
            var found: [Int] = []
            func countAt(_ n: Int) -> Tally.Count {
                let text = lineText(n, []), key = "\(from) 0 0 0 0 \(text)"
                if let c = cache[key] { return c }
                let r = ramble(text, today: today, terms: terms)
                let c = Tally.Count(orders: r.orders, back: r.told == "Went one step back" ? 1 : r.told == "Took back everything" ? .max : 0)
                cache[key] = c; return c
            }
            func look(_ i: Int, _ j: Int, _ less: Int) {
                guard i <= j else { return }; let c = countAt(ends[j]); guard c.orders > less else { return }
                if i < j { let half = (i + j) / 2; look(i, half, less); return look(half + 1, j, countAt(ends[half]).orders) }
                if c.back > 0 { found.removeLast(min(c.back, found.count)) } else { found += Array(repeating: ends[i], count: c.orders - less) }
            }
            look(0, ends.count - 1, 0)
            for p in places { if let i = found.lastIndex(of: p) { found.remove(at: i) } }
            return found
        }
        let from = words.count > 6 && rng.int(4) == 0 ? rng.int(3) : 0
        if refOrders(from: from) != seededOrders(from: from) { ordersOK = false; break }
    }
    expect("Seeded orders search matches reference over 420 random transcripts", ordersOK)

    // 3. Sorter and Reference.Facts caches are safe under concurrent background access
    let altTerms = Term.standard + [Term(id: 21, subjects: [Subject("Pharmacology"), Subject("Maternal Nursing")])]
    let group = DispatchGroup()
    let okLock = NSLock()
    var concOK = true
    for i in 0..<8 {
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            let localTerms = i % 2 == 0 ? Term.standard : altTerms
            let sr = Sorter(today: today, terms: localTerms)
            let cands = [Candidate(aim: .listed(UUID()), work: Work(title: "Quiz", subject: "Ethics"), spoken: 0)]
            for _ in 0..<20 {
                let r = ramble("Funda quiz on Monday. Change the quiz to Tuesday.", today: today, terms: localTerms)
                if r.works.count != 1 { okLock.withLock { concOK = false } }
                if case .none = find("ethics quiz", among: cands, turn: 1, sorter: sr) { okLock.withLock { concOK = false } }
            }
            group.leave()
        }
    }
    group.wait()
    expect("Sorter and Reference caches are safe across concurrent tasks", concOK)
}
