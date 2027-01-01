import Foundation

// A word as it was heard, and how sure the Mac is of it, from 0 to 1. While a word may still change, there is nothing to say about that.
struct Word: Equatable { var text: String, sure: Double? = nil }

// Her own words: the names of her subjects, the words of her trade, and what she has put right before. The Mac has never heard most of them,
// but it says how sure it is of every word. Where it is not, one of hers that sounds alike takes the place. Nothing here needs more than a few kilobytes.
struct Vocabulary {
    // The words as they were heard, and what she had said
    struct Lesson: Codable, Equatable { var heard: String, meant: String }
    private enum Sort: Int, CaseIterable { case type, name, pair, past, word }
    private struct Entry {
        let text: String, letters: String, sound: String, first: String, sort: Sort
        let wordCount: Int, soundLen: Int, hasSpace: Bool
        let soundBytes: [UInt8]?, letterBytes: [UInt8]?
        let soundFirst: UInt8?, letterFirst: UInt8?
    }
    private let entries: [Entry], exact: [String: Int], lessons: [(heard: [String], sound: String, meant: String)]
    private let bySort: [[Entry]], namePairEntries: [Entry], names: [Entry]

    // Words a first-year nursing student says and a recognizer for everybody does not expect
    private static let trade = ["vital signs", "coverage", "medical asepsis", "surgical asepsis", "asepsis", "handwashing", "hand hygiene", "bed making", "bed bath", "wound care", "stethoscope", "penlight", "sphygmomanometer", "thermometer", "blood pressure", "pulse rate", "respiratory rate", "general survey", "health history", "health declaration", "physical assessment", "nursing care plan", "nursing process", "drug study", "case study", "concept map", "reflection paper", "reaction paper", "position paper", "group reporting", "interview form", "consent form", "acknowledgement form", "teaching plan", "return demonstration", "scrub suit", "patient gown", "syllabus", "catheterization", "Nightingale", "ascaris", "protozoa", "deontology", "utilitarianism", "stress management"]
    // How a word sounds when the recognizer was this unsure of it: the furthest one of hers may be from it
    private static func reach(_ sure: Double) -> Double { sure < 0.35 ? 0.34 : sure < 0.5 ? 0.3 : sure < 0.75 ? 0.25 : sure < 0.9 ? 0.13 : 0 }
    // Of a word that may still change nothing is known yet
    private static let open = 0.7

    init(_ terms: [Term], _ items: [Work] = [], _ lessons: [Lesson] = []) {
        var all: [Entry] = [], seen: Set<String> = []
        func add(_ s: String, _ sort: Sort) {
            let l = Vocabulary.letters(s); guard l.count > 2, seen.insert(l).inserted else { return }
            let snd = Hearing.sound(l)
            let sb = Hearing.codeBytes(snd), lb = Hearing.codeBytes(l)
            let wc = s.split(separator: " ").count
            all.append(Entry(
                text: s, letters: l, sound: snd,
                first: s.split(separator: " ").first.map { Vocabulary.letters(String($0)) } ?? "",
                sort: sort, wordCount: wc, soundLen: snd.count, hasSpace: s.contains(" "),
                soundBytes: sb, letterBytes: lb, soundFirst: sb?.first, letterFirst: lb?.first
            ))
        }
        for s in terms.last?.subjects ?? [] {
            for n in ([s.name] + s.short) where !Hearing.words.contains(n.lowercased()) {
                let name = n.split(separator: " ").map { ["of", "and"].contains($0) ? String($0) : String($0).raised }.joined(separator: " "); add(name, .name)
                // Said in one breath they run together: "funderer dem", "micro paralab"
                if !n.contains(" ") { add("\(name) retdem", .pair); add("\(name) lab", .pair) }
            }
        }
        // Earlier semesters stay in vocabulary so past subjects are still recognized when mentioned
        for t in terms.dropLast().reversed() {
            for s in t.subjects {
                for n in ([s.name] + s.short) where !Hearing.words.contains(n.lowercased()) {
                    let name = n.split(separator: " ").map { ["of", "and"].contains($0) ? String($0) : String($0).raised }.joined(separator: " "); add(name, .past)
                }
            }
        }
        add("retdem", .type)
        for s in Vocabulary.trade { add(s, .word) }
        // What she writes on her sheet she also says
        for w in items.suffix(200) { for s in Vocabulary.phrases("\(w.title); \(w.note)") { add(s, .word) } }
        var buckets = Array(repeating: [Entry](), count: Sort.allCases.count)
        for e in all { buckets[e.sort.rawValue].append(e) }
        entries = all; bySort = buckets
        namePairEntries = all.filter { $0.sort == .name || $0.sort == .pair }
        names = buckets[Sort.name.rawValue].filter { $0.letters.count > 3 }
        exact = Dictionary(uniqueKeysWithValues: all.enumerated().map { ($1.letters, $0) })
        self.lessons = lessons.map { l in let h = l.heard.split(separator: " ").map { Vocabulary.letters(String($0)) }; return (h, Hearing.sound(h.joined()), l.meant) }
    }

    // Two words side by side that are not everyday ones: "medical asepsis", "stress management"
    private static func phrases(_ s: String) -> [String] {
        s.split { ".,;:()&/+\u{201C}\u{201D}".contains($0) }.flatMap { part -> [String] in
            let w = part.split(separator: " ").map(String.init); return zip(w, w.dropFirst()).filter { a, b in [a, b].allSatisfy { $0.count > 3 && $0.allSatisfy(\.isLetter) } && a.count + b.count > 10 }.map { "\($0) \($1)".lowercased() }
        }
    }
    // MARK: Learning

    // The oldest go first, and nothing longer than a few words is one
    static let most = 200, longest = 80
    // Words that sound like each other and are all real. One in the place of another is a change of mind, and a lesson would turn a diagnosis around.
    private static let medical = "^(?:(?:hyper|hypo|tachy|brady|intra|inter|endo|peri|dys)\\p{L}{3,}|\\p{L}{2,}(?:tension|emia|itis|ectomy|o[st]?tomy|algia|pnea|cardia|uria|scopy|plegia|paresis|phagia|phasia|lysis|trophy|[cs]illin|mycin)|infections?|injections?|infusions?|inspections?|incisions?|excisions?|lesions?|ingestions?|indigestion|digestion|congestion|perfusion|effusion|transfusion|palpations?|palpitations?|percussions?|auscultation|respirations?|perspiration|aspiration|inspiration|expiration|abductions?|adductions?|flexion|extension|eversion|inversion|arter(?:y|ies|ial)|veins?|venous|acute|chronic|systolic|diastolic|anterior|posterior|superior|inferior|medial|lateral|proximal|distal|oral|aural|nasal|rectal|renal|ileum|ilium|mucus|mucous|sutures?|fractures?|pulses?|prostate|prostrate|ureters?|urethra|carpal|tarsal|femur|humerus|tibia|fibula|sepsis|antisepsis|asepsis|aseptic|septic|antiseptic|insulin|glucagon|heparin|morphine|glucose|sodium|potassium|calcium|patients?|impatient|vaccin\\p{L}+|virus|viral|bacteria|bacterial|fungal|tumou?rs?|ulcers?|edema|eczema|enema|emesis|dialysis|diagnosis|prognosis|cyanosis|stenosis|thrombosis|sclerosis|cirrhosis|psychosis|neurosis|seizures?|strokes?|shock|wounds?)$"
    private static let colors = "^(?:black|blue|red|green|yellow|white|brown|pink|purple|violet|orange|gr[ae]y|maroon|gold|silver|beige|navy)$"
    private static let meantDatePattern = "^(?:\(Hearing.weekday)|\(Hearing.month)|today|tomorrow|tonight|\(Hearing.number)|\(Hearing.places.joined(separator: "|")))$"
    private static let pairSkipPattern = "^(?:\(Sorter.Kind.any)|\(Hearing.weekday)|\(Hearing.month))$"
    // The word she put in place of another, and that other one was right as well
    private static func isMeant(_ word: String) -> Bool { let w = word.trimmingCharacters(in: .punctuationCharacters); return w.contains(where: \.isNumber) || Pattern.has(medical, in: w) || Pattern.has(colors, in: w) || Pattern.has(meantDatePattern, in: w) }
    private static func changed(_ l: Lesson) -> [String] {
        let a = l.heard.lowercased().split(separator: " ").map(String.init), b = l.meant.lowercased().split(separator: " ").map(String.init); return a.count == b.count ? zip(a, b).filter { $0 != $1 }.map(\.0) : a.filter { !b.contains($0) }
    }
    // What is known with these added, and how to say it
    static func learn(_ new: [Lesson], into old: [Lesson]) -> (all: [Lesson], says: String) {
        var all = old, heard: [String] = [], kept: [String] = []
        func key(_ s: String) -> String { s.split(separator: " ").map { letters(String($0)) }.joined(separator: " ") }
        for l in new {
            let h = key(l.heard), m = key(l.meant)
            guard !h.isEmpty, !m.isEmpty, h != m, l.heard.count + l.meant.count <= longest, !changed(l).contains(where: isMeant), all.last(where: { key($0.heard) == h })?.meant != l.meant else { continue }
            // Turned around, the older one was wrong, and both ways would only swap the words
            if let i = all.firstIndex(where: { key($0.heard) == m && key($0.meant) == h }) { all.remove(at: i); kept.append("\(l.heard) stays as it is"); continue }
            all.removeAll { key($0.heard) == h }; all.append(l); heard.append("\(l.heard) \(heard.isEmpty ? "is heard as" : "as") \(l.meant)")
        }
        return (all.suffix(most), "From now on, " + (heard + kept).joined(separator: ", "))
    }
    // What she corrected by hand, two words at a time, where old and new sound alike. What the app knows was heard right, and she only changed her mind.
    static func lessons(from old: Work, to new: Work, _ terms: [Term]) -> [Lesson] {
        let names = terms.flatMap(\.subjects).flatMap { [$0.name] + $0.short }
        return [(old.title, new.title), (old.note, new.note)].flatMap { pairs($0, $1, known: names + trade) }
    }
    private static func pairs(_ old: String, _ new: String, known: [String]) -> [Lesson] {
        func cut(_ s: String) -> [String] { s.split(whereSeparator: \.isWhitespace).map { $0.trimmingCharacters(in: .punctuationCharacters) }.filter { !$0.isEmpty } }
        let a = cut(old), b = cut(new), low = a.map { $0.lowercased() }, now = b.map { $0.lowercased() }
        let front = zip(low, now).prefix { $0 == $1 }.count, back = min(zip(low.reversed(), now.reversed()).prefix { $0 == $1 }.count, min(a.count, b.count) - front)
        let was = front..<(a.count - back), its = front..<(b.count - back); guard !was.isEmpty, !its.isEmpty else { return [] }
        var spans: [(Range<Int>, Range<Int>)] = []
        if was.count == its.count {
            for i in stride(from: was.lowerBound, to: was.upperBound, by: 2) { let r = i..<min(i + 2, was.upperBound); spans.append((r, r)) }
        } else if max(was.count, its.count) <= 3 { spans = [(was, its)] }
        // One word alone gets the one beside it: "vitamin" is a word, "vitamin signs" is none
        spans = spans.map { x, y in
            guard x.count == 1, y.count == 1 else { return (x, y) }
            if x.upperBound < a.count, y.upperBound < b.count { return (x.lowerBound..<x.upperBound + 1, y.lowerBound..<y.upperBound + 1) }
            return x.lowerBound > 0 ? (x.lowerBound - 1..<x.upperBound, y.lowerBound - 1..<y.upperBound) : (x, y)
        }
        let text = " " + low.joined(separator: " ") + " ", phrases = known.map { $0.lowercased() }.filter { text.contains(" \($0) ") }.flatMap { $0.split(separator: " ").map(String.init) }
        return spans.compactMap { x, y in
            let h = low[x].joined(separator: " "), m = now[y].joined(separator: " "), other = x.count == y.count ? zip(low[x], now[y]).filter { $0 != $1 }.map(\.0) : Array(low[x])
            guard h != m, !(h + m).contains(where: \.isNumber), !letters(h).isEmpty, !letters(m).isEmpty, Hearing.apart(Hearing.sound(letters(h)), Hearing.sound(letters(m))) <= 0.45 else { return nil }
            guard !other.contains(where: { phrases.contains($0) || Pattern.has(pairSkipPattern, in: $0) }) else { return nil }
            // The first letter of a title is raised for the sheet, not by her
            let said = y.map { k in k == 0 && b[k].dropFirst() == b[k].dropFirst().lowercased() ? now[k] : b[k] }.joined(separator: " ")
            return Lesson(heard: h, meant: said)
        }
    }

    static func letters(_ s: String) -> String {
        guard s.utf8.allSatisfy({ $0 < 128 }) else {
            return s.folding(options: .diacriticInsensitive, locale: nil).lowercased().filter(\.isLetter)
        }
        return s.utf8.withContiguousStorageIfAvailable { src in
            lettersFast(src)
        } ?? Array(s.utf8).withUnsafeBufferPointer { lettersFast($0) }
    }
    @inline(__always)
    private static func lettersFast(_ src: UnsafeBufferPointer<UInt8>) -> String {
        withUnsafeTemporaryAllocation(of: UInt8.self, capacity: max(src.count, 1)) { buf in
            var n = 0
            for var c in src {
                if c >= 65 && c <= 90 { c += 32 }
                if c >= 97 && c <= 122 { buf[n] = c; n += 1 }
            }
            return n == 0 ? "" : String(decoding: UnsafeBufferPointer(start: buf.baseAddress, count: n), as: UTF8.self)
        }
    }

    // MARK: Reading what was heard

    func read(_ words: [Word]) -> String {
        // Types come first so a mended "red dem" can trigger "for the retdem"
        var w = pass(learned(words), [.type])
        w = funda(w)
        for sort in [[Sort.name, .pair], [.past], [.word]] { w = pass(w, sort) }
        return w.map(\.text).joined(separator: " ")
    }
    private static let fundaRealSet: Set<String> = ["for", "from"]
    private static let fundaTriggerSet: Set<String> = ["phone", "phoned", "fund", "fun", "found"]
    private static let fundaArticleSet: Set<String> = ["the", "de", "da", "a"]
    private static let fundaNextPattern = "^(?:\(Sorter.Kind.strong)|long|lec|lecture|lab|rle)$"
    private static let fundaBlockSet: Set<String> = ["bring", "buy", "need", "needs", "study", "studying", "review", "reviewing", "reviewer", "prepare", "preparing", "ready", "print", "wear", "read", "pay", "submit", "practice", "practicing", "memorize", "finish", "get", "make", "cram", "note", "notes", "topic", "topics", "coverage", "score", "scores", "result", "results", "grade", "grades", "answer", "answers", "use", "used", "required", "moved", "absent", "excused", "late"]
    // "Funda quiz" is heard as "for the quiz" and "phone the quiz". Said clearly it is that, and so it is behind a verb that goes with it: "study for the quiz".
    private func funda(_ words: [Word]) -> [Word] {
        guard exact["funda"] != nil, words.count > 2 else { return words }; var out = words, i = 0
        func low(_ k: Int) -> String { out[k].text.trimmingCharacters(in: .punctuationCharacters).lowercased() }
        while i + 2 < out.count {
            defer { i += 1 }
            let li = low(i), real = Vocabulary.fundaRealSet.contains(li)
            guard real || Vocabulary.fundaTriggerSet.contains(li), Vocabulary.fundaArticleSet.contains(low(i + 1)), let sure = out[i].sure, sure < (real ? 0.5 : 0.65) else { continue }
            guard !Vocabulary.ends(out[i]), !Vocabulary.ends(out[i + 1]), Pattern.has(Vocabulary.fundaNextPattern, in: low(i + 2)) else { continue }
            let from = (out[..<i].lastIndex { ".!?".contains($0.text.last ?? " ") } ?? -1) + 1
            if (from..<i).contains(where: { Vocabulary.fundaBlockSet.contains(low($0)) }) { continue }
            out.replaceSubrange(i...(i + 1), with: [Word(text: "Funda", sure: 1)])
        }
        return out
    }
    // What she has put right once is put right from then on
    private func learned(_ words: [Word]) -> [Word] {
        guard !lessons.isEmpty else { return words }; var out: [Word] = [], i = 0
        let lets = words.map { Vocabulary.letters($0.text) }
        let endsArr = words.map { Vocabulary.ends($0) }
        while i < words.count {
            let hit = lessons.first { l in
                let n = l.heard.count; guard n > 0, i + n <= words.count else { return false }
                guard (i..<(i + n - 1)).allSatisfy({ !endsArr[$0] }) else { return false }
                let said = lets[i..<(i + n)]; if said.elementsEqual(l.heard) { return true }
                let sure = words[i..<(i + n)].map { $0.sure ?? Vocabulary.open }.min()!
                return l.sound.count > 3 && sure < 0.9 && Hearing.apart(Hearing.sound(said.joined()), l.sound, limit: 0.12) <= 0.12
            }
            guard let hit else { out.append(words[i]); i += 1; continue }
            out.append(Word(text: hit.meant + Vocabulary.tail(words[i + hit.heard.count - 1].text), sure: 1)); i += hit.heard.count
        }
        return out
    }
    private static func ends(_ w: Word) -> Bool { w.text.last.map { ".!?;:,".contains($0) } ?? false }
    private static func tail(_ s: String) -> String { String(s.reversed().prefix { ".!?;:,".contains($0) }.reversed()) }

    private static let kinds = "^(?:\(Sorter.Kind.any)|lab|lec|lecture|rle|class|\\d+-item|long|surprise|practical|practicum|books?|notes?|teaching)$"
    // Words that only hold others together. They are swallowed by a name only when the Mac was unsure of them as well.
    private static let smallSet: Set<String> = ["a", "an", "the", "and", "or", "is", "are", "was", "on", "in", "at", "for", "of", "to", "by", "with", "from", "as", "it", "its", "we", "i", "you", "he", "she", "they", "my", "our", "that", "this", "be", "has", "have", "do", "not", "no", "so", "then"]
    // Before a verb: "to read them" is no retdem, "to fund a project" no subject
    private static let doingSet: Set<String> = ["to", "i", "we", "you", "they", "he", "she", "must", "should", "will", "can", "could", "please", "let"]
    private static let dayPreSet: Set<String> = ["on", "is", "are", "this", "next", "was", "due", "moved"]
    private static let dayNextPattern = "^(?:\(Hearing.weekday)|\(Hearing.month)|the|this|next|tomorrow|moved|due|on|now)$"
    private static let typeAfterSet: Set<String> = ["on", "for", "in", "is", "this", "next", "tomorrow", "the", "and", "by", "at", "due", "about"]
    private static let ledSet: Set<String> = ["for", "in", "sa"]

    // What a name has swallowed of the next word: "P comets on the 22nd", "Pcommon Ethics"
    private static let swallowed = [("^(?:e|i)ts?$", ", it's"), ("^m?[aeo]n$", " and")]

    private struct PassMeta {
        let bare: [String], lets: [String], ends: [Bool], hasDig: [Bool]
        let isSmall: [Bool], isTyped: [Bool], isName: [Bool], isPlain: [Bool], isDoing: [Bool]
        let sure: [Double], rawSure: [Double], isLowerFirst: [Bool]
    }
    private func meta(for w: [Word]) -> PassMeta {
        let n = w.count
        var bare = [String](), lets = [String](), ends = [Bool](), hasDig = [Bool]()
        var isSmall = [Bool](), isTyped = [Bool](), isName = [Bool](), isPlain = [Bool](), isDoing = [Bool]()
        var sure = [Double](), rawSure = [Double](), isLowerFirst = [Bool]()
        bare.reserveCapacity(n); lets.reserveCapacity(n); ends.reserveCapacity(n); hasDig.reserveCapacity(n)
        isSmall.reserveCapacity(n); isTyped.reserveCapacity(n); isName.reserveCapacity(n); isPlain.reserveCapacity(n); isDoing.reserveCapacity(n)
        sure.reserveCapacity(n); rawSure.reserveCapacity(n); isLowerFirst.reserveCapacity(n)
        for x in w {
            let b = x.text.trimmingCharacters(in: .punctuationCharacters).lowercased()
            let l = Vocabulary.letters(x.text)
            bare.append(b); lets.append(l); ends.append(Vocabulary.ends(x)); hasDig.append(x.text.contains(where: \.isNumber))
            isSmall.append(Vocabulary.smallSet.contains(b))
            isTyped.append(Pattern.has(Vocabulary.kinds, in: b))
            isName.append(exact[l].map { entries[$0].sort == .name } ?? false)
            isPlain.append(Hearing.isPlain(b))
            isDoing.append(Vocabulary.doingSet.contains(b))
            sure.append(x.sure ?? Vocabulary.open); rawSure.append(x.sure ?? 1)
            isLowerFirst.append(x.text.first?.isLowercase == true)
        }
        return PassMeta(bare: bare, lets: lets, ends: ends, hasDig: hasDig, isSmall: isSmall, isTyped: isTyped, isName: isName, isPlain: isPlain, isDoing: isDoing, sure: sure, rawSure: rawSure, isLowerFirst: isLowerFirst)
    }

    private func pass(_ words: [Word], _ sorts: [Sort]) -> [Word] {
        guard !words.isEmpty else { return words }
        let m = meta(for: words)
        let pool: [Entry] = sorts.count == 1 ? bySort[sorts[0].rawValue] : (sorts == [.name, .pair] ? namePairEntries : entries.filter { sorts.contains($0.sort) })
        let hasName = sorts.contains(.name), sortSet = sorts
        var out: [Word] = [], i = 0; out.reserveCapacity(words.count)
        while i < words.count {
            guard let (text, n) = match(words, i, sortSet, pool, hasName, m) else { out.append(words[i]); i += 1; continue }
            out += text.split(separator: " ").map { Word(text: String($0), sure: 1) }; out[out.count - 1].text += Vocabulary.tail(words[i + n - 1].text); i += n
        }
        return out
    }
    // The one of her words that begins here, and how many of the heard ones it takes
    private func match(_ w: [Word], _ i: Int, _ sorts: [Sort], _ pool: [Entry], _ hasName: Bool, _ m: PassMeta) -> (String, Int)? {
        var best: (String, Int)?, most = 0.0
        let doing = i > 0 && m.isDoing[i - 1] && !m.ends[i - 1]
        if doing { return nil }
        let starts = i == 0 || m.ends[i - 1]
        let led = i > 0 && Vocabulary.ledSet.contains(m.bare[i - 1])
        let prevOkForType = i == 0 || m.ends[i - 1] || m.isSmall[i - 1] || m.isTyped[i - 1] || m.isPlain[i - 1]
        let first = m.lets[i]
        var letters = "", minSure = 1.0, hasDigit = false, hasSmallHi = false, hasSmallLo = false, minUnsure = 1.0
        for n in 1...4 where i + n <= w.count {
            let k = i + n - 1
            if n > 1, m.ends[k - 1] { break }
            letters += m.lets[k]
            let sk = m.sure[k]; if sk < minSure { minSure = sk }
            if n > 1 && sk < minUnsure { minUnsure = sk }
            if m.hasDig[k] { hasDigit = true }
            if m.isSmall[k] {
                if m.rawSure[k] >= 0.6 { hasSmallHi = true }
                if m.rawSure[k] >= 0.3 { hasSmallLo = true }
            }
            guard letters.count > 1, !hasDigit else { continue }
            let last = i + n == w.count || m.ends[k]
            let nextIdx = i + n
            let hasNext = nextIdx < w.count
            let nextBare = hasNext ? m.bare[nextIdx] : ""
            let nextNextBare = nextIdx + 1 < w.count ? m.bare[nextIdx + 1] : ""
            let day = (!last || (hasNext && m.isLowerFirst[nextIdx])) && Vocabulary.dayPreSet.contains(nextBare) && Pattern.has(Vocabulary.dayNextPattern, in: nextNextBare)
            let next = !last && hasNext && m.isTyped[nextIdx]
            let row = !last && hasNext && m.isName[nextIdx]
            // Letter for letter it is hers, however it was cut into words: "path fit", "pen light"
            if let ek = exact[letters], minSure < 1 {
                let e = entries[ek]
                guard sorts.contains(e.sort) else { continue }
                if e.sort == .name, e.wordCount < n, m.isSmall[k], !next { continue }
                let score = Double(e.soundLen) + 1; if score > most { most = score; best = (e.text, n) }; continue
            }
            // "In health assessment" is that subject with a word before it
            if n > 1, m.isSmall[i], exact[String(letters.dropFirst(first.count))] != nil { continue }
            let reach = Vocabulary.reach(minSure); guard reach > 0, !hasSmallHi else { continue }
            let loose = hasSmallLo
            if hasName, n < 3, day || next || last || row, let e = names.first(where: { letters.hasPrefix($0.letters) }), let more = Vocabulary.swallowed.first(where: { Pattern.has($0.0, in: String(letters.dropFirst(e.letters.count))) }) {
                let score = Double(e.soundLen) + 0.5; if score > most { most = score; best = (e.text + more.1, n) }; continue
            }
            // Words that make sense by themselves are what she said, unless the Mac was all but guessing
            if n == 1, m.isSmall[i] || Hearing.isPlain(letters) && minSure >= (next ? 0.25 : 0.2) { continue }
            let key = Hearing.sound(letters), keyLen = key.count
            let keyBytes = Hearing.codeBytes(key), letBytes = Hearing.codeBytes(letters)
            let keyFirst = keyBytes?.first, letFirst = letBytes?.first
            let beside = prevOkForType || (nextBare == "for" && nextIdx + 1 < w.count && m.isName[nextIdx + 1])
            let firstPlainHi = n > 1 && m.isPlain[i] && m.rawSure[i] >= 0.6
            let unsure = n > 1 ? minUnsure : 1.0
            let typeAfterOk = n != 1 || last || Vocabulary.typeAfterSet.contains(nextBare)
            for e in pool where abs(e.soundLen - keyLen) <= 2 {
                if e.soundLen <= 2 {
                    guard e.sound == key else { continue }
                    let okSmall = minSure < 0.6 && Hearing.apart(letters, e.letters) <= 0.4
                    let okName = e.sort == .name && letters.count >= 4 && minSure < 0.35 && (led || next || day) && Hearing.apart(letters, e.letters) <= 0.5
                    guard okSmall || okName else { continue }
                }
                if firstPlainHi && e.first != first { continue }
                var may = reach, pastSpell = false
                switch e.sort {
                // A name stands before a type or a day, or behind "for" and "in"
                case .name:
                    if next { may += 0.06 }
                    else if led, last || day { may -= 0.02 }
                    else if day || row || starts && last { may -= minSure < 0.35 ? 0 : 0.05 }
                    else if led { may -= 0.1 }
                    else if e.first != first { continue }
                    if starts && last && !(next || day || led || row) && (n > 1 && e.first != first || Hearing.apart(letters, e.letters, limit: 0.42) > 0.42) { continue }
                    // Guard multi-word names and single-word names spanning multiple heard words against unrelated spellings
                    if n > 1, e.hasSpace, e.first != first, Hearing.apart(letters, e.letters, limit: 0.45) > 0.45 { continue }
                    if n > 1, !e.hasSpace, Hearing.apart(letters, e.letters, limit: 0.55) > 0.55 { continue }
                    // "Health vegan": the first word is right, so the second is one that goes with it
                    if n > 1, e.first == first, e.letters != first, unsure < 0.9 { may = max(may, 0.2) }
                    if loose { may = min(may, 0.13) }
                case .past:
                    guard n == 1, letters.count >= 5, abs(letters.count - e.letters.count) <= 1, led || next else { continue }
                    let wLimit = 1.0 / Double(max(letters.count, e.letters.count))
                    guard Hearing.apart(letters, e.letters, limit: wLimit) * Double(max(letters.count, e.letters.count)) <= 1.0 else { continue }
                    may = min(reach, 0.25); pastSpell = true
                case .pair:
                    if (n == 1 && letters.count <= 6) || !(next || day || led || last || row) { continue }
                    may = min(may, 0.15)
                case .type:
                    if !beside || !typeAfterOk { continue }
                case .word:
                    guard !loose, n == e.wordCount || n < 3, e.soundLen > 3, e.soundFirst == keyFirst || (e.soundFirst == nil && e.sound.first == key.first) else { continue }
                    may = minSure < 0.6 ? min(reach, 0.2) : 0.02
                }
                let far: Double
                if pastSpell {
                    far = (keyBytes != nil && e.soundBytes != nil) ? keyBytes!.withUnsafeBufferPointer { kb in e.soundBytes!.withUnsafeBufferPointer { eb in Hearing.apartBytes(kb, eb) } } : Hearing.apart(key, e.sound)
                } else {
                    far = (keyBytes != nil && e.soundBytes != nil) ? keyBytes!.withUnsafeBufferPointer { kb in e.soundBytes!.withUnsafeBufferPointer { eb in Hearing.apartBytes(kb, eb, limit: may) } } : Hearing.apart(key, e.sound, limit: may)
                    guard far <= may, far * Double(max(keyLen, e.soundLen)) <= (letFirst == e.letterFirst && letFirst != nil || letters.first == e.letters.first ? 1.5 : 1) else { continue }
                }
                let written = (letBytes != nil && e.letterBytes != nil) ? letBytes!.withUnsafeBufferPointer { lb in e.letterBytes!.withUnsafeBufferPointer { eb in Hearing.apartBytes(lb, eb) } } : Hearing.apart(letters, e.letters)
                guard pastSpell || written <= 0.7 || (far <= 0.13 && next) else { continue }
                // The one that explains most of what was heard; of two that sound the same, the one that is written more like it
                let score = Double(e.soundLen) * (1 - 2 * far) - written; if score > most { most = score; best = (e.text, n) }
            }
        }
        return best
    }
}
