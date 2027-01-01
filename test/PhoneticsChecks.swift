import Foundation

func checkPhonetics() {
    // Old reference implementations of Hearing.sound and Hearing.apart
    func refSound(_ s: String) -> String {
        var t = s.folding(options: .diacriticInsensitive, locale: nil).lowercased().filter(\.isLetter)
        for (a, b) in [("ph", "f"), ("gh", ""), ("wh", "w"), ("qu", "kw"), ("ign", "in"), ("alm", "am"), ("ck", "k"), ("chem", "kem"), ("ch", "s"), ("sh", "s"), ("th", "\u{3B8}"), ("x", "ks"), ("ce", "se"), ("ci", "si")] {
            t = t.replacingOccurrences(of: a, with: b)
        }
        let made: [Character: Character] = ["\u{3B8}": "\u{3B8}", "b": "p", "p": "p", "f": "f", "v": "f", "d": "t", "t": "t", "c": "k", "g": "k", "k": "k", "q": "k", "s": "s", "z": "s", "j": "s", "m": "n", "n": "n", "l": "l", "r": "r"]
        var out = "", was: Character?; for c in t { let k = made[c]; if let k, k != was { out.append(k) }; was = k }
        return out
    }
    func refApart(_ a: String, _ b: String) -> Double {
        let a = Array(a), b = Array(b); if a == b { return 0 }
        func loss(_ s: [Character], _ i: Int) -> Double { s[i] == "r" || s[i] == "t" && i > 0 && "nk".contains(s[i - 1]) ? 0.5 : 1 }
        func swap(_ x: Character, _ y: Character) -> Double { if x == y { return 0 }; switch Set([x, y]) { case ["\u{3B8}", "t"]: return 0; case ["\u{3B8}", "f"], ["\u{3B8}", "s"]: return 0.25; case ["p", "f"]: return 0.5; default: return 1 } }
        var row = [0.0]; for j in b.indices { row.append(row[j] + loss(b, j)) }
        for i in a.indices { var next = [row[0] + loss(a, i)]; for j in b.indices { next.append(min(row[j] + swap(a[i], b[j]), row[j + 1] + loss(a, i), next[j] + loss(b, j))) }; row = next }
        return row[b.count] / Double(max(a.count, b.count, 1))
    }

    // Targeted edge cases covering rule interactions (chh, cign, pghh, p-h, diacritics, theta)
    let edges = ["", "a", "dtchhs", "doaklhcignt", "chhh", "chhth", "pghh", "phgh", "p-h", "qghu", "ighn", "aghlm", "cghk", "cghhem", "cghe", "cghi", "chem", "chemistry", "thigh", "calm", "sign", "quick", "when", "box", "ceiling", "city", "pharaoh", "Miércoles", "Sábado", "café", "naïve", "θtfs"]
    var soundBad = 0
    for w in edges { if Hearing.sound(w) != refSound(w) { soundBad += 1; print("  sound edge:", w, Hearing.sound(w), "want", refSound(w)) } }
    expect("Hearing.sound matches reference on edge cases", soundBad == 0)

    // Deterministic random fuzz for sound and apart
    let alpha = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_' \u{00E9}\u{00F1}\u{03B8}")
    let soundAlpha = Array("abcdfghklmnprstθ")
    var rng: UInt64 = 0x123456789ABCDEF0
    func nextInt(_ n: Int) -> Int { rng = rng &* 6364136223846793005 &+ 1442695040888963407; return Int((rng >> 33) % UInt64(n)) }
    var fuzzSoundBad = 0
    for _ in 0..<2000 {
        let len = nextInt(14)
        let s = String((0..<len).map { _ in alpha[nextInt(alpha.count)] })
        if Hearing.sound(s) != refSound(s) { fuzzSoundBad += 1 }
    }
    expect("Hearing.sound matches reference on 2000 random strings", fuzzSoundBad == 0)

    var fuzzApartBad = 0, limitBad = 0
    for _ in 0..<2000 {
        let a = String((0..<nextInt(12)).map { _ in soundAlpha[nextInt(soundAlpha.count)] })
        let b = String((0..<nextInt(12)).map { _ in soundAlpha[nextInt(soundAlpha.count)] })
        let got = Hearing.apart(a, b), want = refApart(a, b)
        if got != want { fuzzApartBad += 1 }
        let lim = Double(nextInt(5)) * 0.1
        let bounded = Hearing.apart(a, b, limit: lim)
        if (bounded <= lim) != (want <= lim) { limitBad += 1 }
    }
    expect("Hearing.apart returns exact Double on 2000 random pairs", fuzzApartBad == 0)
    expect("Hearing.apart limit matches threshold on 2000 random pairs", limitBad == 0)

    // Pattern.has matches Pattern.find != nil
    let patOk = Pattern.has("^quiz$", in: "QUIZ") && !Pattern.has("^quiz$", in: "quizzes") && Pattern.has("^(?:\(Hearing.month))$", in: "January") && !Pattern.has("^(?:\(Hearing.month))$", in: "maybe")
    expect("Pattern.has matches case-insensitive word patterns", patOk)

    // Thread-safe Pattern.broken concurrent stress check
    let g = DispatchGroup()
    for i in 0..<8 {
        g.enter()
        DispatchQueue.global().async {
            for j in 0..<20 {
                _ = Pattern.has("^\(i)_\(j)$", in: "0_0")
                _ = Hearing.sound("pharma\(i)\(j)tion")
                _ = Hearing.apart("fnt", "fn\(i)")
            }
            g.leave()
        }
    }
    g.wait()
    expect("Pattern and Hearing are safe from background threads", Pattern.broken.isEmpty)

    // A name of several words goes to small letters first, also without a comma, and the first name that fits wins over a later exact one
    let extra = [Term(id: 11, subjects: [Subject("Purposive Communication Two", short: []), Subject("Health Economics", short: [])])]
    expect("a name cut by the one before it stays in small letters", Hearing.mend("quiz in Purposive Communication Health Economics", extra) == "quiz in Purposive Communication Two economics")
    for (first, second) in [("Health Assesment", "Health Assessment"), ("Health Assessment", "Health Assesment")] {
        let near = [Term(id: 11, subjects: [Subject(first, short: []), Subject(second, short: [])])]
        expect("the first of two names alike wins", [first, second].allSatisfy { Hearing.mend($0.lowercased(), near) == first })
    }
}
