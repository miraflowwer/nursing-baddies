import Foundation

// Patterns are compiled once, because a ramble is read again with every few words
enum Pattern {
    private static let made: NSCache<NSString, NSRegularExpression> = { let c = NSCache<NSString, NSRegularExpression>(); c.countLimit = 1024; return c }()
    private static let nothing = try! NSRegularExpression(pattern: "(?!)"), lock = NSLock()
    // A pattern that cannot be read finds nothing, instead of closing the app in the middle of a sentence. The checks look here.
    private static var _broken: [String] = []
    static var broken: [String] { lock.withLock { _broken } }
    private static func compiled(_ p: String) -> NSRegularExpression {
        if let r = made.object(forKey: p as NSString) { return r }
        let r = try? NSRegularExpression(pattern: p, options: .caseInsensitive)
        if r == nil { lock.withLock { _broken.append(p) } }
        made.setObject(r ?? nothing, forKey: p as NSString); return r ?? nothing
    }
    static func has(_ p: String, in s: String) -> Bool { compiled(p).firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) != nil }
    static func find(_ p: String, in s: String) -> (at: Range<String.Index>, parts: [String])? {
        guard let m = compiled(p).firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)), let at = Range(m.range, in: s) else { return nil }
        return (at, (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: s).map { String(s[$0]) } ?? "" })
    }
    static func all(_ p: String, in s: String) -> [Range<String.Index>] { compiled(p).matches(in: s, range: NSRange(location: 0, length: s.utf16.count)).compactMap { Range($0.range, in: s) } }
    static func swap(_ p: String, _ with: String, in s: String) -> String { compiled(p).stringByReplacingMatches(in: s, range: NSRange(location: 0, length: s.utf16.count), withTemplate: with) }
    // The same, with a sentence of its own for each place
    static func change(_ p: String, in s: String, _ by: ([String]) -> String?) -> String {
        let ms = compiled(p).matches(in: s, range: NSRange(location: 0, length: s.utf16.count)); if ms.isEmpty { return s }
        var out = s
        for m in ms.reversed() {
            let parts = (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: s).map { String(s[$0]) } ?? "" }
            if let at = Range(m.range, in: out), let new = by(parts) { out.replaceSubrange(at, with: new) }
        }
        return out
    }
    static func words(_ p: String) -> String { "(?<![\\p{L}\\p{N}])(?:\(p))(?![\\p{L}\\p{N}])" }
    static func any(_ list: [String]) -> String { list.map(NSRegularExpression.escapedPattern).joined(separator: "|") }
}

// From what the recognizer wrote to words the sorter can rely on
enum Hearing {
    // Said at the end, it stops the listening
    static let ending = "(?:(?:and |so )?(?:i think )?(?:that'?s|that is) (?:all|it|everything)(?: for (?:now|today|tonight|this week|the week))?|(?:i'?m|we'?re) done|nothing else|no more|(?:ayun|iyon|yun|'yun) ?lang(?: naman)?|wala na(?:ng iba)?|stop listening)"
    static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    // Whole names only: "may" and "mar" alone are words of their own
    static let month = "jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?"
    // Sunday first. Filipino took its weekdays from Spanish, and a listener that knows no Filipino writes them in either way.
    static let week = ["sunday|linggo|domingo", "monday|lunes|loones", "tuesday|martes", "wednesday|mi+[ey]*rk[ou]les|mi[eé]rcoles", "thursday|h?uw?ebes|jueves", "friday|b[iy]+[ei]rnes|viernes", "saturday|s[aá]bado"]
    // Shortened, a day needs a word before it: "sat" and "sun" are words too
    static let brief = ["sun", "mon", "tues?", "wed", "thu(?:rs?)?", "fri", "sat"]
    static var weekday: String { week.joined(separator: "|") }
    static let ones = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"]
    static let tens = ["twenty": 20, "thirty": 30, "forty": 40, "fifty": 50]
    static let places = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth", "eleventh", "twelf(?:th)?", "thirteenth", "fourteenth", "fifteenth", "sixteenth", "seventeenth", "eighteenth", "nineteenth", "twentieth", "twenty[- ]first", "twenty[- ]second", "twenty[- ]third", "twenty[- ]fourth", "twenty[- ]fifth", "twenty[- ]sixth", "twenty[- ]seventh", "twenty[- ]eighth", "twenty[- ]ninth", "thirtieth", "thirty[- ]first"]
    static let number = "\\d{1,3}|(?:twenty|thirty|forty|fifty)(?:[- ](?:one|two|three|four|five|six|seven|eight|nine))?|" + ones.dropFirst().reversed().joined(separator: "|")
    static func figure(_ s: String) -> Int? {
        let t = s.lowercased(); if let n = Int(t) { return n }; if let n = ones.firstIndex(of: t) { return n }
        let p = t.split { $0 == " " || $0 == "-" }.map(String.init); guard let ten = p.first.flatMap({ tens[$0] }) else { return nil }
        return p.count == 1 ? ten : ones.firstIndex(of: p[1]).map { ten + $0 }
    }

    // "Two hundred fifty", "a thousand five hundred"
    static func sum(_ s: String) -> Int? {
        var all = 0, now = 0
        for w in s.lowercased().split(whereSeparator: { $0 == " " || $0 == "-" }).map(String.init) where w != "and" {
            if w == "hundred" { now = max(now, 1) * 100 } else if w == "thousand" { all += max(now, 1) * 1000; now = 0 } else if let n = w.hasPrefix("a") ? 1 : figure(w) { now += n } else { return nil }
        }
        return all + now
    }

    private static let tidyDotTimeRx = "\\b(\\d{1,2})\\.(00|15|30|45)\\b(?! ?(?:%|percent))"
    private static let tidyDueRx = "\\b(?:do|dear|dew|jew) (?=(?:on |by |next |this )?(?:\(week.joined(separator: "|"))|tomorrow|\(month) \\d))"
    private static let tidySentenceGlueRx = "(?<=[\\p{L}\\d][.!?])(?=(?-i:[A-Z][a-z]))"
    private static let tidyCommaAfterRx = "(^|[.!?] )(also|and|plus|then|but|so), (?=\\p{L})"
    private static let tidyBusyWeekRx = "\\b((?:this|next) (?:week|month|day) (?:is|will be|is going to be|looks) (?:(?:super|very|so|really|pretty|quite|kinda|a bit) )*(?:busy|crazy|hectic|full|packed|loaded|toxic|light|free|stressful)),? (?=\\p{L})"
    private static let tidyAmPmDotRx = "(?<=\\d|\\b(?:\(ones.dropFirst().joined(separator: "|"))|thirty|fifteen|clock)) ?([ap])\\.? ?m\\b(\\.?)(\\s+\\S+)?"
    private static let tidyAmPmStartRx = "^(?:\(week.joined(separator: "|"))|\(month))\\b"
    private static let tidyHourMinAmPmRx = "\\b(\(ones[1...12].reversed().joined(separator: "|")))[ -](?:oh[ -])?(\(number)) ?(am|pm)\\b"
    private static let tidyNumAmPmRx = "\\b(\(number))(?:[ -](o'?clock|thirty|fifteen|forty[- ]five))? ?(am|pm)\\b"
    private static let tidyRangeAmPmRx = "\\b(\(number)) ?(?:to|until|till|-) ?(?=\\d{1,2}(?::\\d\\d)?[ap]m\\b)"
    private static let tidyAtNumRx = "\\bat (\(number))(?:[ -](o'?clock|thirty|fifteen|forty[- ]five))?\\b(?![:-])"
    private static let tidySumRx = "\\b((?:an?|\(number)) (?:hundred|thousand)(?:(?: and)? (?:\(number)|hundred|thousand))*)(?= (?:pesos?|words?|items?|points?|pages?)\\b)"
    private static let tidyCounted = "chapters?|pages?|groups?|numbers?|units?|modules?|lessons?|exercises?|topics?|parts?|sections?|homework|hw|quiz|rdr|week|case|experiment|activity"
    private static let tidyCountedRangeRx = "\\b(\(tidyCounted)) (\(number))(?:( ?(?:to|and|-|through|until) ?)(\(number)))?\\b"
    private static let tidyCountedListRx = "\\b(\(tidyCounted)) ((?:\\d+(?:, and |, | and | & ))+)(\(number))(?=\\b(?! (?:\(Sorter.Kind.any)|items?|points?|minutes?)))"
    private static let tidyCountedJoinRx = "\\b(\(tidyCounted)) \\d+(?:, ?\\d+)+(?:,? and \\d+)?\\b"
    private static let tidyToOrRx = "\\b(\(number)) (?:to|or) (?=(?:\(number))[- ](?:minutes?|pages?|slides?|words?|hours?|copies|days?|weeks?)\\b)"
    private static let tidyNumUnitRx = "\\b(\(number))[- ](items?|points?|percent|pages?|questions?|pesos?|slides?|minutes?|hours?|words?|copies|days?|weeks?)\\b"
    private static let tidyMonthOrdRx = "\\b(\(month)) (?:the )?(\(places.reversed().joined(separator: "|")))\\b"
    private static let tidyOrd10to31Rx = "\\b(\(places[9...].reversed().joined(separator: "|")))\\b"
    private static let tidyOrd1to9Rx = "\\b(?:on )?the (\(places[0..<9].joined(separator: "|")))(?= of (?:\(month))\\b|[.,!?]|$)"
    private static let tidyMonthNumRx = "\\b(\(month)) (\(number))\\b"
    private static let tidyMonthSpanRx = "\\b((?:\(month)) \\d{1,2}) ?(?:and|to|until|through|-) ?(\\d{1,2})\\b(?!:| ?(?:[ap]m|-?items?|points?|pages?|percent|pesos?|minutes?|\(month))\\b)"
    private static let tidyWeekdayDateRx = "\\b(\(week.joined(separator: "|"))),? (?:the )?(?=(?:\(month))\\.? \\d)"
    private static let tidyWeekdayOrdRx = "\\b(?:on )?(\(week.joined(separator: "|"))),? the (\\d{1,2}(?:st|nd|rd|th))\\b"
    private static let ordinalMap: [String: Int] = {
        var m: [String: Int] = [:]
        for (i, w) in places.enumerated() {
            if w == "twelf(?:th)?" { m["twelf"] = i; m["twelfth"] = i }
            else { m[w.replacingOccurrences(of: "[- ]", with: " ")] = i; m[w.replacingOccurrences(of: "[- ]", with: "-")] = i }
        }
        return m
    }()
    private static let ordinalSuffix: [String] = (0..<places.count).map { i in
        "\(i + 1)\(["st", "nd", "rd"].indices.contains(i % 10) && !(10...12).contains(i) ? ["st", "nd", "rd"][i % 10] : "th")"
    }
    private static let minuteMap = ["thirty": ":30", "fifteen": ":15", "forty-five": ":45", "forty five": ":45"]
    private static let hyphenUnits: Set<String> = ["item", "point", "page", "question"]

    // One way to write letters that were spelled, times and the numbers of chapters, pages and groups
    static func tidy(_ s: String) -> String {
        var t = s
        if s.contains("\u{2019}") { t = t.replacingOccurrences(of: "\u{2019}", with: "'") }
        if t.contains("\u{2018}") { t = t.replacingOccurrences(of: "\u{2018}", with: "'") }
        if t.contains("\u{201C}") { t = t.replacingOccurrences(of: "\u{201C}", with: "") }
        if t.contains("\u{201D}") { t = t.replacingOccurrences(of: "\u{201D}", with: "") }
        if t.contains("\"") { t = t.replacingOccurrences(of: "\"", with: "") }
        if t.contains("\u{2026}") { t = t.replacingOccurrences(of: "\u{2026}", with: ". ") }
        if t.contains("...") { t = t.replacingOccurrences(of: "...", with: ". ") }
        // The recognizer sometimes begins a sentence right behind the last one: "January 20.The"
        t = Pattern.swap(tidySentenceGlueRx, " ", in: t)
        t = Pattern.swap(tidyDotTimeRx, "$1:$2", in: t); t = Pattern.swap("\\binto (weeks|days)\\b", "in two $1", in: t); t = Pattern.swap(tidyDueRx, "due ", in: t)
        // The recognizer hears a pause behind "also", and none behind "next week is super busy"
        t = Pattern.swap(tidyCommaAfterRx, "$1$2 ", in: t)
        t = Pattern.swap(tidyBusyWeekRx, "$1. ", in: t)
        // The points of "a.m." end no sentence, unless the next word begins one
        if t.utf8.contains(where: { $0 == 109 || $0 == 77 }) {
            t = Pattern.change(tidyAmPmDotRx, in: t) { p in
                let next = p[3].trimmingCharacters(in: .whitespaces), starts = next.first?.isUppercase == true && !Pattern.has(tidyAmPmStartRx, in: next)
                return "\(p[1].lowercased())m\(!p[2].isEmpty && (starts || next.isEmpty) ? "." : "")\(p[3])"
            }
            t = Pattern.change(tidyHourMinAmPmRx, in: t) { p in figure(p[1]).flatMap { h in figure(p[2]).flatMap { $0 < 60 ? "\(h):\($0 < 10 ? "0" : "")\($0)\(p[3].lowercased())" : nil } } }
            t = Pattern.change(tidyNumAmPmRx, in: t) { p in figure(p[1]).map { "\($0)\(minuteMap[p[2].lowercased()] ?? "")\(p[3].lowercased())" } }
            t = Pattern.change(tidyRangeAmPmRx, in: t) { p in figure(p[1]).map { "\($0)-" } }
        }
        t = Pattern.change(tidyAtNumRx, in: t) { p in figure(p[1]).flatMap { $0 <= 12 ? "at \($0)\(minuteMap[p[2].lowercased()] ?? "")" : nil } }
        // A quiz after the lab is not a quiz of the lab part
        if t.utf8.contains(where: { $0 == 108 || $0 == 76 }) { t = Pattern.swap("\\b(post|pre)[- ]?lab\\b", "$1-lab", in: t) }
        if t.range(of: "hundred", options: .caseInsensitive) != nil || t.range(of: "thousand", options: .caseInsensitive) != nil {
            t = Pattern.change(tidySumRx, in: t) { p in sum(p[1]).map { "\($0)" } }
        }
        // "chapter one to three", "a ten item quiz", "January twelfth"
        t = Pattern.change(tidyCountedRangeRx, in: t) { p in guard let a = figure(p[2]) else { return nil }; return "\(p[1]) \(a)" + (p[4].isEmpty ? "" : figure(p[4]).map { (p[3].lowercased().contains("and") ? " & " : "-") + "\($0)" } ?? "") }
        while case let next = Pattern.change(tidyCountedListRx, in: t, { p in figure(p[3]).map { p[3].allSatisfy(\.isNumber) ? nil : "\(p[1]) \(p[2])\($0)" } ?? nil }), next != t { t = next }
        // Numbers in a row stay together: "chapters 1, 2 and 3"
        t = Pattern.change(tidyCountedJoinRx, in: t) { p in p[0].replacingOccurrences(of: ", and ", with: " & ").replacingOccurrences(of: " and ", with: " & ").replacingOccurrences(of: ", ", with: ",") }
        t = Pattern.change(tidyToOrRx, in: t) { p in figure(p[1]).map { "\($0)-" } }
        t = Pattern.change(tidyNumUnitRx, in: t) { p in let u = p[2].lowercased(); return figure(p[1]).map { "\($0)\($0 > 1 && hyphenUnits.contains(u) ? "-" : " ")\(u)" } }
        t = Pattern.change(tidyMonthOrdRx, in: t) { p in ordinalMap[p[2].lowercased()].map { "\(p[1]) \($0 + 1)" } }
        t = Pattern.change(tidyOrd10to31Rx, in: t) { p in ordinalMap[p[1].lowercased()].map { ordinalSuffix[$0] } }
        // "The first topic" is no date, "on the first" is one. From ten on there are no topics left.
        t = Pattern.change(tidyOrd1to9Rx, in: t) { p in ordinalMap[p[1].lowercased()].map { "on the \(ordinalSuffix[$0])" } }
        t = Pattern.change(tidyMonthNumRx, in: t) { p in figure(p[2]).map { "\(p[1]) \($0)" } }
        // "January 28 and 29" is one stretch of days
        t = Pattern.swap(tidyMonthSpanRx, "$1-$2", in: t)
        // A weekday beside its date is one date
        t = Pattern.swap(tidyWeekdayDateRx, "", in: t); t = Pattern.swap(tidyWeekdayOrdRx, "on the $2", in: t)
        return t.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    // Her own words come out as others that sound alike, because no recognizer has heard them before
    private static let heard = [
        ("return[- ]demo(?:nstrations?|s)?|r[aei]+[td]+[- ]?(?:d|th|t|g)[aei]+m(?:e|o|s|p|bs)?|r[aei]+[td]em|redeems?|rep dem", "retdem"), ("r\\.? ?l\\.? ?[eu]\\b\\.?|are l\\.? ?e|arle|r\\.? ?ellie|our l\\.? ?e", "RLE"),
        ("r\\.? ?d\\.? ?r\\b\\.?", "RDR"), ("l\\.? ?e\\.? ?c\\b\\.?|leck?|lek|lecure", "LEC"), ("(?:leg|lack|like)(?= (?:quiz|test|exam|long test)\\b)", "LEC"),
        ("e[- ]?books?", "e-book"), ("vital science", "vital signs"), ("(?<=lab |laboratory |isolation |patient |surgical |a |the )(?:gun|gon|gone)", "gown"), ("(?<=acknowledgement |acknowledgment |interview |consent |declaration )(?:forum|formed)", "form"), ("scratch dat|scratched that", "scratch that"),
        ("no,? wa?(?:eight|y)(?=[,.]? (?:\(weekday)|\(month)|tomorrow|today|next|on|at|it'?s|make)\\b)", "no wait"), ("owen(?= remind)", "oh and"), ("(?:pay|fee|free|p\\.? ?e\\.?) uniform", "PE uniform"), ("e contest", "econ test"), ("where(?= (?:\\w+ ){0,2}(?:uniform|scrubs|gown|gloves|mask|shoes|shirt)\\b)", "wear"), ("arg fees?", "org fee"), ("play(?= (?:(?:the|my|our) )?(?:\\w+ )?(?:fees?|dues|bills?|contributions?)\\b)", "pay"),
        // "Quiz in", "quiz and" and "quiz not" run together, and so does "labquiz"
        ("(quiz|exam|test|report)(?:z?es|s) (moved|rescheduled|postponed|cancelled|due)", "$1 is $2"), ("quizes", "quizzes"), ("quized", "quiz"), ("mid term", "midterm"), ("to morrow", "tomorrow"), ("(?<=on )(?:moodal|moodel|noodle|model)(?= (?:and|before|by|then)|[,.]|$)", "Moodle"), ("(?<=then |and )by(?= (?:the|a|an|my|our) (?:\\w+ ){0,3}(?:e-?books?|books?|manuals?|uniform|gloves|gown|scrubs|kit|masks?|thermometer|stethoscope|penlight|supplies))", "buy"), ("cuisine", "quiz in"), ("quizn\\w{2,3}", "quiz not"), ("quiz[aeiu]n(?= (?:retdem|exam|test|report|an?|the)\\b)", "quiz and"), ("quiz[aeiu]n", "quiz in"), ("([a-z]{3,})(?:quiz|kwis|quis)", "$1 quiz"),
        ("(an? (?:\(Sorter.Kind.strong))) (?:2|two)(?=[,.;]|$)", "$1 too"), ("(two|three|four|2|3|4|both|all) retdem", "$1 retdems"),
    ].map { (Pattern.words($0), $1) }
    // These only where one of the subjects is called that
    private static let hers = [("health ed", "health[- ]?(?:aid|head|ad|add|edd)", "health ed"), ("micropara", "micro ?par+[aeiou]?l+ab", "micropara lab"), ("micropara", "micro ?para ?manu[ea]l", "micropara manual")].map { ($0, Pattern.words($1), $2) }
    private static let mendKindWordRx = Pattern.words(Sorter.Kind.all.map(\.words).joined(separator: "|") + "|chapters?|units?|lessons?|topics?|pages?|items?")
    private static let mendForTheRx = "(?:,|(?<=printed|handwritten|typewritten|encoded)) for the (lecture|lab|rle), (?=(?:an?|there(?:'s| is)|we have) )"
    private struct NamedEntry {
        let name: String, letters: String, sound: String, raised: String
        let wordCount: Int, hasSpace: Bool
        let letterFirst: Character?, soundDropFirst: Substring
        let vowel12: Character?, tailFirst: Character?, tailVowel: Character?
        let soundBytes: [UInt8]?, letterBytes: [UInt8]?
    }
    private struct TermTable {
        let terms: [Term]
        let names: Set<String>
        let hersActive: [(String, String)]
        let pauseRules: [(String, String)]
        let inAndRx: String
        let concatRx: String
        let known: [NamedEntry]
        let namesList: [NamedEntry]
        let wholeList: [NamedEntry]
        let knownMultiExact: [String: NamedEntry]
        let namesExact: [String: NamedEntry]
    }
    private static let tableLock = NSLock()
    private static var tables: [TermTable] = []
    private static func vowel(_ s: some StringProtocol) -> Character? { s.first { "aeiou".contains($0) } }
    private static func termTable(for terms: [Term]) -> TermTable {
        if let hit = tableLock.withLock({ tables.first { $0.terms == terms } }) { return hit }
        let names = Set(terms.flatMap(\.subjects).flatMap { [$0.name.lowercased()] + $0.short })
        let hersActive = hers.compactMap { (n, p, w) in names.contains(n) ? (p, w) : nil }
        let pauseRules = names.filter { $0.contains(" ") }.map { n in
            let w = n.split(separator: " ").map { NSRegularExpression.escapedPattern(for: String($0)) }
            return ("\\b" + w.joined(separator: ",? ") + "\\b", NSRegularExpression.escapedTemplate(for: n))
        }
        let sortedNames = names.sorted { $0.count > $1.count }
        let inAndRx = "\\b(quiz|exam|test|retdem|report|reporting|assignment) and (?=(?:\(Pattern.any(sortedNames)))(?: (?:on|this|next|by|due|tomorrow|today|\(weekday))\\b|[.,;]|$))"
        let concatRx = "(?<!\\p{L})(\(Pattern.any(names.filter { $0.count > 3 }.sorted())))(?=(?:lab|lec|lecture|rle|long|quiz|test|exam|retdem|report|reporting)\\b)"
        var known: [NamedEntry] = [], namesList: [NamedEntry] = [], wholeList: [NamedEntry] = []
        var knownMultiExact: [String: NamedEntry] = [:], namesExact: [String: NamedEntry] = [:]
        for t in terms.reversed() {
            for s in t.subjects {
                for raw in [s.name] + s.short {
                    let letStr = raw.lowercased().filter(\.isLetter)
                    let snd = sound(raw)
                    guard snd.count > 2 else { continue }
                    let hasSpace = raw.contains(" ")
                    let tail = letStr.dropFirst()
                    let e = NamedEntry(
                        name: raw, letters: letStr, sound: snd, raised: raw.raised,
                        wordCount: raw.split(separator: " ").count, hasSpace: hasSpace,
                        letterFirst: letStr.first, soundDropFirst: snd.dropFirst(),
                        vowel12: vowel(letStr.prefix(2)), tailFirst: tail.first, tailVowel: vowel(tail),
                        soundBytes: codeBytes(snd), letterBytes: codeBytes(letStr)
                    )
                    known.append(e)
                    if hasSpace {
                        if knownMultiExact[letStr] == nil { knownMultiExact[letStr] = e }
                        if snd.count > 6 {
                            wholeList.append(e)
                        }
                    } else {
                        namesList.append(e)
                        if namesExact[letStr] == nil { namesExact[letStr] = e }
                    }
                }
            }
        }
        let tbl = TermTable(
            terms: terms, names: names, hersActive: hersActive, pauseRules: pauseRules,
            inAndRx: inAndRx, concatRx: concatRx,
            known: known, namesList: namesList, wholeList: wholeList,
            knownMultiExact: knownMultiExact, namesExact: namesExact
        )
        tableLock.withLock {
            tables.removeAll { $0.terms == terms }
            tables.append(tbl)
            if tables.count > 4 { tables.removeFirst() }
        }
        return tbl
    }
    static func mend(_ s: String, _ terms: [Term]) -> String {
        var t = s; for (p, w) in heard { t = Pattern.swap(p, w, in: t) }
        let tbl = termTable(for: terms)
        for (p, w) in tbl.hersActive { t = Pattern.swap(p, w, in: t) }
        // A pause in the middle of a name: "health, education"
        // Needed without a comma too: it also puts the name in small letters, which the steps below rely on
        for (p, w) in tbl.pauseRules { t = Pattern.swap(p, w, in: t) }
        // "In" and "and" sound the same between a type and a subject: "quiz and Ethics on Friday"
        t = Pattern.swap(tbl.inAndRx, "$1 in ", in: t)
        // "FundaLong test"
        t = Pattern.swap(tbl.concatRx, "$1 ", in: t)
        // A heading that the sentence before it ran into: "the form, printed, for the lecture, a quiz"
        if t.range(of: "for the ", options: .caseInsensitive) != nil { t = Pattern.swap(mendForTheRx, ". For the $1, ", in: t) }
        // "Quiz" in the middle of a title is written small
        t = Pattern.change(mendKindWordRx, in: t) { p in p[0].dropFirst() == p[0].dropFirst().lowercased() ? p[0].lowercased() : nil }
        return named(t, tbl)
    }

    // These are words as well as names of subjects: "head to toe assessment" is no subject
    static let words: Set = ["assessment", "communication", "education", "economics", "self", "logic", "nursing", "community", "research", "art"]
    // Words that make sense before a type are what she said, however much they sound like a name: "our last quiz", "a persuasive speech"
    private static let plainSet: Set<String> = [
        "last", "latest", "least", "left", "list", "lost", "first", "next", "final", "mock",
        "make", "making", "maker", "makeup", "make-up", "marked", "missed", "surprise",
        "different", "difficult", "define", "defined", "main", "like", "even", "event", "point",
        "front", "friend", "friends", "friend's", "friends'", "fine", "funny", "format", "fund",
        "bond", "band", "bound", "formed", "framed", "behind", "beyond", "back", "book",
        "background", "begin", "began", "begun", "come", "coin", "broken", "breakdown",
        "program", "programme", "progress", "purpose", "purposes", "proposal", "proposals",
        "propose", "proposed", "perhaps", "persuasive", "passive", "process", "related",
        "released", "literature", "listed", "legacy", "electric", "self", "yourself", "herself",
        "slip", "sleep", "solve", "solved", "silver", "focus", "effect", "effects", "affects",
        "facts", "figures", "drug", "drugs", "risks", "doctor", "doctors", "charges", "tickets",
        "takes", "together", "targets", "tracks", "checks", "degrees", "image", "young", "unique",
        "inquiry", "enquiry", "scores", "docs", "refund", "medicare", "assistant", "mercury",
        "neck", "achievement", "attachment", "attachments", "examined", "shipment", "segment",
        "overnight", "altered", "decrease", "decreased", "younger", "thorax", "ascaris", "health",
        "nursing", "group", "your", "their", "have", "has", "had", "need", "needs", "want", "with",
        "that", "this", "what", "when", "into", "will", "out", "all", "each", "which", "while",
        "print", "epic", "epics",
    ]
    private static let plainDateRx = "^(?:\(week.joined(separator: "|"))|\(month)|tomorrow|today|tonight|\(number))$"
    private static let namedBesideRx = "^(?:\(Sorter.Kind.all.map(\.words).joined(separator: "|"))|lab|lec|lecture|rle|class|\\d+-item|long|surprise|practical|practicum|books?|notes?)$"
    private static let namedArticleSet: Set<String> = ["a", "an", "the", "my", "our", "in", "for", "on", "at", "to", "of", "and", "is", "i", "sa", "ng"]
    private static let namedPronounSet: Set<String> = ["i", "we", "he", "she", "they", "you"]
    private static let namedLedSet: Set<String> = ["for", "in", "sa"]
    private static let namedSuffixRx = "^m?(?:[aeo]n|ed|[ei]ts?|[iu]?s)$"

    static func isPlain(_ s: String) -> Bool {
        let low = s.lowercased()
        return words.contains(s) || plainSet.contains(low) || Pattern.has(plainDateRx, in: s)
    }

    // "Phone to quiz" is a Funda quiz, and so are "thunder quiz" and "Funa quiz"
    private static func named(_ s: String, _ tbl: TermTable) -> String {
        let parts = s.split(separator: " ").map(String.init), count = parts.count
        guard count > 0 else { return s }
        var bare = [String](), low = [String](), endsArr = [Bool]()
        var hasLetter = [Bool](), hasDigit = [Bool]()
        var isBesideArr = [Bool](), isPlainOnlyArr = [Bool](), isExactNameArr = [Bool]()
        var isArticleArr = [Bool](), isPronounArr = [Bool](), isLedArr = [Bool]()
        bare.reserveCapacity(count); low.reserveCapacity(count); endsArr.reserveCapacity(count)
        hasLetter.reserveCapacity(count); hasDigit.reserveCapacity(count)
        isBesideArr.reserveCapacity(count); isPlainOnlyArr.reserveCapacity(count); isExactNameArr.reserveCapacity(count)
        isArticleArr.reserveCapacity(count); isPronounArr.reserveCapacity(count); isLedArr.reserveCapacity(count)
        for p in parts {
            let b = p.trimmingCharacters(in: .punctuationCharacters), l = b.lowercased()
            bare.append(b); low.append(l)
            endsArr.append(p.last.map { ".,;:!?".contains($0) } ?? true)
            hasLetter.append(b.contains(where: \.isLetter))
            hasDigit.append(b.contains(where: \.isNumber))
            isBesideArr.append(Pattern.has(namedBesideRx, in: b))
            isPlainOnlyArr.append(plainSet.contains(l))
            isExactNameArr.append(tbl.namesExact[l] != nil)
            isArticleArr.append(namedArticleSet.contains(l))
            isPronounArr.append(namedPronounSet.contains(l))
            isLedArr.append(namedLedSet.contains(l))
        }
        func name(at i: Int) -> (String, Int, String)? {
            for n in [4, 3, 2, 1] where i + n <= count {
                // An article before a name is not the start of it: "a Pcom speech"
                if n > 1, isArticleArr[i] { continue }
                var ok = true
                for k in i..<(i + n - 1) { if endsArr[k] && parts[k].count >= 3 { ok = false; break } }
                if !ok { continue }
                for k in i..<(i + n) { if !hasLetter[k] || hasDigit[k] { ok = false; break } }
                if !ok { continue }
                let joined: String
                if n == 1 { joined = bare[i] }
                else { joined = bare[i..<(i + n)].joined() }
                let letters = joined.lowercased().filter(\.isLetter)
                let key = sound(joined)
                let keyBytes = codeBytes(key), letBytes = codeBytes(letters)
                // A name of several words needs nothing beside it: "purpose of communication"
                if n > 1 {
                    if let x = tbl.wholeList.first(where: { x in
                        if x.letters == letters { return true }
                        guard x.letterFirst == letters.first else { return false }
                        let lim = x.wordCount == n ? 0.1 : 0.01
                        let d = (keyBytes != nil && x.soundBytes != nil) ? keyBytes!.withUnsafeBufferPointer { kb in x.soundBytes!.withUnsafeBufferPointer { xb in apartBytes(kb, xb, limit: lim) } } : apart(key, x.sound, limit: lim)
                        return d < lim
                    }) { return (x.name, n, "") }
                }
                if n > 3 { continue }
                // Letter for letter it is hers, first the names of two words: "health econ"
                if let x = tbl.knownMultiExact[letters] { return (x.name, n, "") }
                if let x = tbl.namesExact[letters] { return (n == 1 && words.contains(letters) ? bare[i] : x.raised, n, "") }
                if n == 1, let x = tbl.namesList.first(where: { letters.hasPrefix($0.letters) && Pattern.has(namedSuffixRx, in: String(letters.dropFirst($0.letters.count))) }) { return (x.name, 1, letters.hasSuffix("n") ? " and" : "") }
                // By sound alone it needs one of her words beside it, or it stands at the end after "for" or "in". Another name works as well: "Feecom and Ethics".
                let row = n == 1 && ((i + 1 < count && isExactNameArr[i + 1] && endsArr[i]) || (i > 0 && isExactNameArr[i - 1] && endsArr[i - 1]) || (i + 2 < count && bare[i + 1] == "and" && isExactNameArr[i + 2]) || (i > 1 && bare[i - 1] == "and" && isExactNameArr[i - 2]))
                let next = i + n < count && !endsArr[i + n - 1] && isBesideArr[i + n]
                let last = i > 0 && n < 3 && endsArr[i + n - 1] && isLedArr[i - 1]
                guard letters.count > 2, next || last || row || (n == 1 && letters.count > 5), !isBesideArr[i + n - 1] else { continue }
                var hasPlain = false; for k in i..<(i + n) { if isPlainOnlyArr[k] { hasPlain = true; break } }
                if hasPlain { continue }
                if i > 0 && isPronounArr[i - 1] { continue }
                // Spoken after another word, "Pcom" loses its first letter
                if n == 1, next, let x = tbl.namesList.first(where: { $0.vowel12 == nil && $0.tailFirst == letters.first && $0.tailVowel == letters.dropFirst().first && key == $0.soundDropFirst }) { return (x.name, 1, "") }
                guard letters.count > 3 else { continue }
                // Of two that sound the same, the one that is written more like it
                let alone = letters.count > 5 && i > 0 && isLedArr[i - 1] ? 0.13 : letters.count > 7 ? 0.1 : -1
                let maxFar = (next || last || row) ? max(0.0, n == 1 ? (next || row ? 0.2 : alone) : 0.0) : (n == 1 ? alone : -1.0)
                if maxFar < 0 { continue }
                var bestName: String?, bestFar = Double.infinity, bestWritten = Double.infinity
                for x in tbl.namesList {
                    let f = (keyBytes != nil && x.soundBytes != nil) ? keyBytes!.withUnsafeBufferPointer { kb in x.soundBytes!.withUnsafeBufferPointer { xb in apartBytes(kb, xb, limit: maxFar) } } : apart(key, x.sound, limit: maxFar)
                    guard f <= maxFar else { continue }
                    if f < bestFar {
                        let wr = (letBytes != nil && x.letterBytes != nil) ? letBytes!.withUnsafeBufferPointer { lb in x.letterBytes!.withUnsafeBufferPointer { xb in apartBytes(lb, xb) } } : apart(letters, x.letters)
                        bestFar = f; bestWritten = wr; bestName = x.name
                    } else if f == bestFar {
                        let wr = (letBytes != nil && x.letterBytes != nil) ? letBytes!.withUnsafeBufferPointer { lb in x.letterBytes!.withUnsafeBufferPointer { xb in apartBytes(lb, xb) } } : apart(letters, x.letters)
                        if wr < bestWritten { bestWritten = wr; bestName = x.name }
                    }
                }
                if let x = bestName, (bestFar == 0 && (next || last || row)) || (n == 1 && bestFar <= (next || row ? 0.2 : alone)) { return (x, n, "") }
            }
            return nil
        }
        var out: [String] = [], i = 0; out.reserveCapacity(count)
        while i < count {
            guard let (x, n, more) = name(at: i) else { out.append(parts[i]); i += 1; continue }
            out.append((more.isEmpty && words.contains(x.lowercased()) ? x : x.split(separator: " ").map { ["of", "and"].contains($0) ? String($0) : String($0).raised }.joined(separator: " ")) + more + parts[i + n - 1].suffix(1).filter { ".,;:!?".contains($0) }); i += n
        }
        return out.joined(separator: " ")
    }
    // The consonants of a word by the place in the mouth where they are made, without the vowels. The "th" has a place of its own.
    private static let theta: UInt8 = 0x80
    private static let soundMade: [UInt8] = {
        var t = [UInt8](repeating: 0, count: 128)
        for (k, v) in [("b", "p"), ("p", "p"), ("f", "f"), ("v", "f"), ("d", "t"), ("t", "t"), ("c", "k"), ("g", "k"), ("k", "k"), ("q", "k"), ("s", "s"), ("z", "s"), ("j", "s"), ("m", "n"), ("n", "n"), ("l", "l"), ("r", "r")] {
            t[Int(k.utf8.first!)] = v.utf8.first!
        }
        return t
    }()
    static func sound(_ s: String) -> String {
        guard s.utf8.allSatisfy({ $0 < 128 }) else { return soundSlow(s) }
        return s.utf8.withContiguousStorageIfAvailable { src in
            soundFast(src)
        } ?? Array(s.utf8).withUnsafeBufferPointer { soundFast($0) }
    }
    private static func soundSlow(_ s: String) -> String {
        var t = s.folding(options: .diacriticInsensitive, locale: nil).lowercased().filter(\.isLetter)
        for (a, b) in [("ph", "f"), ("gh", ""), ("wh", "w"), ("qu", "kw"), ("ign", "in"), ("alm", "am"), ("ck", "k"), ("chem", "kem"), ("ch", "s"), ("sh", "s"), ("th", "\u{3B8}"), ("x", "ks"), ("ce", "se"), ("ci", "si")] { t = t.replacingOccurrences(of: a, with: b) }
        let made: [Character: Character] = ["\u{3B8}": "\u{3B8}", "b": "p", "p": "p", "f": "f", "v": "f", "d": "t", "t": "t", "c": "k", "g": "k", "k": "k", "q": "k", "s": "s", "z": "s", "j": "s", "m": "n", "n": "n", "l": "l", "r": "r"]
        var out = "", was: Character?; for c in t { let k = made[c]; if let k, k != was { out.append(k) }; was = k }
        return out
    }
    @inline(__always)
    private static func soundFast(_ src: UnsafeBufferPointer<UInt8>) -> String {
        let cap = src.count
        return withUnsafeTemporaryAllocation(of: UInt8.self, capacity: max(cap, 1)) { buf in
            var n = 0, hasGH = false
            var idx = 0
            while idx < cap {
                var c = src[idx]; idx += 1
                if c >= 65 && c <= 90 { c += 32 }
                guard c >= 97 && c <= 122 else { continue }
                // Rule 1 ("ph" -> "f") runs before "gh" removal
                if c == 112 && idx < cap {
                    var nxt = src[idx]; if nxt >= 65 && nxt <= 90 { nxt += 32 }
                    if nxt == 104 { buf[n] = 102; n += 1; idx += 1; continue }
                    // Find next letter skipping non-letters for "ph"
                    var peek = idx
                    while peek < cap {
                        var pc = src[peek]; if pc >= 65 && pc <= 90 { pc += 32 }
                        if pc >= 97 && pc <= 122 {
                            if pc == 104 { buf[n] = 102; n += 1; idx = peek + 1; c = 0 }
                            break
                        }
                        peek += 1
                    }
                    if c == 0 { continue }
                }
                if c == 104 && n > 0 && buf[n - 1] == 103 { hasGH = true }
                buf[n] = c; n += 1
            }
            if hasGH {
                var r = 0, w = 0
                while r < n {
                    if buf[r] == 103 && r + 1 < n && buf[r + 1] == 104 { r += 2; continue }
                    buf[w] = buf[r]; w += 1; r += 1
                }
                n = w
            }
            return withUnsafeTemporaryAllocation(of: UInt8.self, capacity: max(n * 2, 1)) { out in
                var o = 0, was: UInt8 = 0, i = 0
                @inline(__always) func emit(_ k: UInt8) {
                    if k != 0 && k != was {
                        if k == theta { out[o] = 0xCE; out[o + 1] = 0xB8; o += 2 }
                        else { out[o] = k; o += 1 }
                    }
                    was = k
                }
                while i < n {
                    let c = buf[i]
                    if i + 1 < n {
                        let c1 = buf[i + 1]
                        if c == 99 { // 'c'
                            if c1 == 104 { // "ch" or "chem" or "chh" -> "sh" -> "s"
                                if i + 3 < n && buf[i + 2] == 101 && buf[i + 3] == 109 {
                                    emit(107); emit(0); emit(110); i += 4; continue
                                }
                                emit(115)
                                i += (i + 2 < n && buf[i + 2] == 104) ? 3 : 2
                                continue
                            }
                            if c1 == 107 { emit(107); i += 2; continue } // "ck" -> "k"
                            if c1 == 101 || c1 == 105 { // "ce"/"ci" -> "se"/"si" ("cign" -> "cin" -> "sin")
                                if c1 == 105 && i + 3 < n && buf[i + 2] == 103 && buf[i + 3] == 110 {
                                    emit(115); emit(0); emit(110); i += 4; continue
                                }
                                emit(115); emit(0); i += 2; continue
                            }
                        } else if c == 115 && c1 == 104 { emit(115); i += 2; continue } // "sh" -> "s"
                        else if c == 116 && c1 == 104 { emit(theta); i += 2; continue } // "th" -> θ
                        else if c == 113 && c1 == 117 { emit(107); emit(0); i += 2; continue } // "qu" -> "kw"
                        else if c == 119 && c1 == 104 { emit(0); i += 2; continue } // "wh" -> "w"
                        else if i + 2 < n && c == 105 && c1 == 103 && buf[i + 2] == 110 { emit(0); emit(110); i += 3; continue } // "ign" -> "in"
                        else if i + 2 < n && c == 97 && c1 == 108 && buf[i + 2] == 109 { emit(0); emit(110); i += 3; continue } // "alm" -> "am"
                    }
                    if c == 120 { emit(107); emit(115); i += 1; continue } // "x" -> "ks"
                    emit(soundMade[Int(c)]); i += 1
                }
                return String(decoding: UnsafeBufferPointer(start: out.baseAddress, count: o), as: UTF8.self)
            }
        }
    }
    // Compact code bytes for sound/apart (ASCII < 0x80, 0x80 = θ). Returns nil if non-ASCII other than θ.
    static func codeBytes(_ s: String) -> [UInt8]? {
        var out: [UInt8] = []; out.reserveCapacity(s.utf8.count)
        let u = s.utf8; var i = u.startIndex
        while i < u.endIndex {
            let b = u[i]; i = u.index(after: i)
            if b < 0x80 { out.append(b) }
            else if b == 0xCE && i < u.endIndex && u[i] == 0xB8 { out.append(theta); i = u.index(after: i) }
            else { return nil }
        }
        return out
    }
    @inline(__always)
    private static func fillCodes(_ s: String, into dst: UnsafeMutableBufferPointer<UInt8>) -> Int? {
        let u = s.utf8; var i = u.startIndex, n = 0
        while i < u.endIndex {
            guard n < dst.count else { return nil }
            let b = u[i]; i = u.index(after: i)
            if b < 0x80 { dst[n] = b; n += 1 }
            else if b == 0xCE && i < u.endIndex && u[i] == 0xB8 { dst[n] = theta; n += 1; i = u.index(after: i) }
            else { return nil }
        }
        return n
    }
    // How far two of these are apart, from 0 to 1. An "r", or a "t" behind an "n", is easily lost.
    static func apart(_ a: String, _ b: String) -> Double {
        let maxLen = 64
        if a.utf8.count <= maxLen * 2 && b.utf8.count <= maxLen * 2 {
            let r = withUnsafeTemporaryAllocation(of: UInt8.self, capacity: maxLen) { ab in
                guard let an = fillCodes(a, into: ab) else { return -1.0 }
                return withUnsafeTemporaryAllocation(of: UInt8.self, capacity: maxLen) { bb in
                    guard let bn = fillCodes(b, into: bb) else { return -1.0 }
                    return apartBytes(UnsafeBufferPointer(start: ab.baseAddress, count: an), UnsafeBufferPointer(start: bb.baseAddress, count: bn), limit: -1)
                }
            }
            if r >= 0 { return r }
        }
        return apartSlow(a, b)
    }
    static func apart(_ a: String, _ b: String, limit: Double) -> Double {
        let maxLen = 64
        if a.utf8.count <= maxLen * 2 && b.utf8.count <= maxLen * 2 {
            let r = withUnsafeTemporaryAllocation(of: UInt8.self, capacity: maxLen) { ab in
                guard let an = fillCodes(a, into: ab) else { return -1.0 }
                return withUnsafeTemporaryAllocation(of: UInt8.self, capacity: maxLen) { bb in
                    guard let bn = fillCodes(b, into: bb) else { return -1.0 }
                    return apartBytes(UnsafeBufferPointer(start: ab.baseAddress, count: an), UnsafeBufferPointer(start: bb.baseAddress, count: bn), limit: limit)
                }
            }
            if r >= 0 { return r }
        }
        return apartSlow(a, b)
    }
    @inline(__always)
    static func apartBytes(_ a: UnsafeBufferPointer<UInt8>, _ b: UnsafeBufferPointer<UInt8>, limit: Double = -1) -> Double {
        let an = a.count, bn = b.count
        if an == bn && (an == 0 || memcmp(a.baseAddress, b.baseAddress, an) == 0) { return 0 }
        let denom = Double(max(an, bn, 1))
        let cap = limit >= 0 ? (limit + 1e-9) * denom : Double.infinity
        @inline(__always) func loss(_ s: UnsafeBufferPointer<UInt8>, _ i: Int) -> Double {
            let c = s[i]
            return (c == 114 || (c == 116 && i > 0 && (s[i - 1] == 110 || s[i - 1] == 107))) ? 0.5 : 1.0
        }
        @inline(__always) func swap(_ x: UInt8, _ y: UInt8) -> Double {
            if x == y { return 0 }
            if (x == theta && y == 116) || (x == 116 && y == theta) { return 0 }
            if (x == theta && (y == 102 || y == 115)) || ((x == 102 || x == 115) && y == theta) { return 0.25 }
            if (x == 112 && y == 102) || (x == 102 && y == 112) { return 0.5 }
            return 1.0
        }
        let stride = bn + 1
        return withUnsafeTemporaryAllocation(of: Double.self, capacity: stride * 2) { mem in
            var row = mem.baseAddress!, next = mem.baseAddress! + stride
            row[0] = 0
            for j in 0..<bn { row[j + 1] = row[j] + loss(b, j) }
            for i in 0..<an {
                let la = loss(a, i), ai = a[i]
                var n0 = row[0] + la
                next[0] = n0
                var rowMin = n0
                for j in 0..<bn {
                    let lb = loss(b, j)
                    let s = row[j] + swap(ai, b[j])
                    let d = row[j + 1] + la
                    let ins = n0 + lb
                    n0 = min(s, min(d, ins))
                    next[j + 1] = n0
                    if n0 < rowMin { rowMin = n0 }
                }
                if rowMin > cap { return limit + 1.0 }
                Swift.swap(&row, &next)
            }
            return row[bn] / denom
        }
    }
    private static func apartSlow(_ a: String, _ b: String) -> Double {
        let a = Array(a), b = Array(b); if a == b { return 0 }
        func loss(_ s: [Character], _ i: Int) -> Double { s[i] == "r" || s[i] == "t" && i > 0 && "nk".contains(s[i - 1]) ? 0.5 : 1 }
        func swap(_ x: Character, _ y: Character) -> Double { if x == y { return 0 }; switch Set([x, y]) { case ["\u{3B8}", "t"]: return 0; case ["\u{3B8}", "f"], ["\u{3B8}", "s"]: return 0.25; case ["p", "f"]: return 0.5; default: return 1 } }
        var row = [0.0]; for j in b.indices { row.append(row[j] + loss(b, j)) }
        for i in a.indices { var next = [row[0] + loss(a, i)]; for j in b.indices { next.append(min(row[j] + swap(a[i], b[j]), row[j + 1] + loss(a, i), next[j] + loss(b, j))) }; row = next }
        return row[b.count] / Double(max(a.count, b.count, 1))
    }

    static func sentences(_ s: String) -> [String] {
        var out: [String] = [], now = ""; let c = Array(s)
        for (i, x) in c.enumerated() {
            now.append(x)
            // A full stop inside a number, after one letter or in "p. 11" ends nothing
            let short = x == "." && (i + 1 < c.count && !c[i + 1].isWhitespace || Pattern.find("(?:^|\\s)(?:[a-z]|dr|mr|mrs|ms|vs|no|p|pp|ch|rm)\\.$", in: now) != nil)
            if x == "\n" || ".!?;".contains(x) && !short { out.append(now); now = "" }
        }
        return (out + [now]).map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " .!?;,\n")) }.filter { !$0.isEmpty }
    }
}
