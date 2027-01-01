import Foundation

func checkAccuracy() {
    let v = Vocabulary(Term.standard)
    func hear(_ pairs: [(String, Double)]) -> String {
        v.read(pairs.map { Word(text: $0.0, sure: $0.1) })
    }
    func subjects(_ text: String) -> [String] {
        ramble(text, today: t).works.map(\.subject)
    }

    // Positive: joined subject + lab/retdem compounds
    expect("joined microparalab resolves to Micropara lab",
           hear([("microparalab", 0.5), ("report", 0.85), ("tomorrow", 0.9)]).lowercased().hasPrefix("micropara lab"))
    expect("joined microperolab resolves to Micropara lab",
           hear([("microperolab", 0.45), ("manual", 0.85)]).lowercased().hasPrefix("micropara lab"))
    expect("joined fundaretdem resolves to Funda retdem",
           hear([("submit", 0.8), ("fundaretdem", 0.5), ("monday", 0.9)]).lowercased().contains("funda retdem"))

    // Positive: funda detection runs after type normalization
    expect("low-sure for the red dem becomes Funda retdem",
           hear([("quiz", 0.85), ("for", 0.25), ("the", 0.6), ("red", 0.25), ("dem", 0.25), ("friday", 0.9)]).lowercased().contains("funda retdem"))
    expect("low-sure from the quiz becomes Funda quiz",
           hear([("from", 0.25), ("the", 0.6), ("quiz", 0.85), ("monday", 0.9)]).lowercased().hasPrefix("funda quiz"))

    // Past subjects: exact or single word >= 5 letters, 1 letter off, before type or after for/in/sa
    expect("biocem before quiz (1 letter off) resolves to BIOCHEM",
           hear([("biocem", 0.65), ("quiz", 0.85), ("friday", 0.9)]).lowercased().contains("biochem"))
    expect("exact anaphy after in resolves to ANAPHY",
           hear([("quiz", 0.85), ("in", 0.8), ("anaphy", 0.7), ("monday", 0.9)]).lowercased().contains("anaphy"))
    expect("two-word ana fee must not become ANAPHY",
           !hear([("quiz", 0.85), ("in", 0.8), ("ana", 0.3), ("fee", 0.35), ("monday", 0.9)]).lowercased().contains("anaphy"))
    expect("be calm before quiz must not become BIOCHEM",
           !hear([("be", 0.5), ("calm", 0.5), ("quiz", 0.85), ("on", 0.9), ("friday", 0.9)]).lowercased().contains("biochem"))

    // Positive: short-sound subject match at very low confidence before a date
    expect("low-sure eken before date resolves to Econ",
           hear([("quiz", 0.8), ("and", 0.4), ("eken", 0.2), ("on", 0.8), ("thursday", 0.85)]).lowercased().contains("econ"))

    // Positive: RLU mishearing of RLE
    says("RLU mends to RLE", Hearing.mend("Health Assessment RLU return demo Monday", Term.standard),
         "Health Assessment RLE retdem Monday")

    // Section-scoped date carry after standalone "Also on Monday."
    let sameSec = ramble("For health assessment RLE, there's a manual. Pages 1 to 3. Also on Monday. There's a quiz too. And the signed waiver.", today: t).works
    expect("Also on Monday carries to quiz and waiver in the same section",
           sameSec.count == 3 && sameSec.allSatisfy { $0.due == day(2027, 1, 4) })

    let newPart = ramble("For health assessment RLE, there's a manual. Pages 1 to 3. Also on Monday. For the lecture, a quiz about history.", today: t).works
    expect("new part section clears heading carry from Also on Monday",
           newPart.count == 2 && newPart[0].due == day(2027, 1, 4) && newPart[1].due == nil && newPart[1].part == "LEC")

    let newSubj = ramble("For health assessment RLE, there's a manual. Pages 1 to 3. Also on Monday. For ethics, a reflection paper.", today: t).works
    expect("new subject section clears heading carry from Also on Monday",
           newSubj.count == 2 && newSubj[0].due == day(2027, 1, 4) && newSubj[1].subject == "Ethics" && newSubj[1].due == nil)

    let midDate = ramble("For health assessment RLE, there's a manual. Pages 1 to 3. Also on Monday. A report on Wednesday. A quiz about vital signs.", today: t).works
    expect("a new date in between ends the heading carry",
           midDate.count == 3 && midDate[0].due == day(2027, 1, 4) && midDate[1].due == day(2027, 1, 6) && midDate[2].due == nil)

    let alsoThenTue = ramble("For funda, there's a worksheet. Also on Monday. On Tuesday a quiz.", today: t).works
    expect("also on Monday followed by on Tuesday a quiz stays separate",
           alsoThenTue.count == 2 && alsoThenTue[0].due == day(2027, 1, 4) && alsoThenTue[1].due == day(2027, 1, 5))

    // Positive: general Mend / Vocabulary behavior
    says("quiz and Econ on Tuesday parses as Health Economics",
         subjects("Quiz and Econ on Tuesday").joined(separator: "|"), "Health Economics")
    expect("pecom report resolves to Pcom report",
           hear([("pecom", 0.5), ("report", 0.85), ("on", 0.9), ("friday", 0.9)]).lowercased().contains("pcom report"))
    expect("split health econ stays Health Econ",
           hear([("health", 0.8), ("econ", 0.8), ("quiz", 0.9)]).lowercased().hasPrefix("health econ"))
    expect("Taglish biochem quiz parses subject and date",
           ramble("May quiz sa biochem bukas.", today: t).works.first.map { $0.subject == "BIOCHEM" && $0.due == day(2027, 1, 1) } ?? false)
    expect("garbled red dem after pathfit becomes retdem",
           ramble("Pathfit red dem on Wednesday", today: t).works.first.map { $0.subject == "Pathfit" && $0.type == "Retdem" } ?? false)

    // Negative: ordinary words near subjects must not turn into subjects
    let halfFit = hear([("half", 0.37), ("fit", 0.55), ("reporting", 0.85), ("tomorrow", 0.9)]).lowercased()
    expect("half fit reporting must not become Health Ed or Health Econ",
           !halfFit.contains("health ed") && !halfFit.contains("health econ"))
    let halfFig = hear([("half", 0.27), ("fig", 0.09), ("reporting", 0.85), ("tomorrow", 0.9)]).lowercased()
    expect("half fig reporting must not become Health Econ or Health Ed",
           !halfFig.contains("health econ") && !halfFig.contains("health ed"))
    let theresA = hear([("there's", 0.44), ("a", 0.20), ("retdem", 0.8), ("tomorrow", 0.9)]).lowercased()
    expect("there's a retdem must not become Ethics", !theresA.contains("ethics"))

    // Negative: 'for the' behind a verb must not become Funda
    expect("study for the quiz stays for the quiz",
           !hear([("study", 0.9), ("for", 0.35), ("the", 0.5), ("quiz", 0.9)]).lowercased().contains("funda"))
    expect("buy notebook for the exam stays not Funda",
           !hear([("buy", 0.9), ("the", 0.8), ("notebook", 0.9), ("for", 0.35), ("the", 0.5), ("exam", 0.9)]).lowercased().contains("funda"))
    expect("for the group meeting stays not Funda",
           !hear([("for", 0.35), ("the", 0.5), ("group", 0.8), ("meeting", 0.9), ("on", 0.9), ("friday", 0.9)]).lowercased().contains("funda"))

    // Negative: plain English words must not become subjects or types
    expect("read the book does not become retdem",
           !hear([("read", 0.4), ("the", 0.4), ("book", 0.9)]).lowercased().contains("retdem"))
    expect("our last quiz stays without a subject",
           ramble("Our last quiz was on Monday.", today: t).works.allSatisfy { $0.subject.isEmpty })
    expect("bring a penlight for the demo stays without a subject",
           ramble("Bring a penlight for the demo tomorrow.", today: t).works.allSatisfy { $0.subject.isEmpty })

    // Negative: pronoun + date fragment does not invent a deadline titled You
    let youFrag = ramble("Report on the 12th or 13th. You in, 13th.", today: t).works
    expect("pronoun You in 13th does not create a spurious deadline",
           !youFrag.contains { $0.title.lowercased() == "you" })

    // Negative: distinct deadlines must not be merged
    expect("two different subjects on the same day stay two",
           ramble("Ethics quiz on Tuesday and Health Assessment quiz on Tuesday.", today: t).works.count == 2)
    expect("same subject on two different days stay two",
           ramble("Pcom quiz on Monday and Pcom quiz on Wednesday.", today: t).works.count == 2)

    // Negative: earlier-semester subjects containing ordinary words do not fire on ordinary speech
    expect("art gallery visit does not become ART APP",
           ramble("Art gallery visit on Friday.", today: t).works.allSatisfy { $0.subject.isEmpty })

    // Negative dictionary sweep: 160 ordinary phrases at sure 0.3, 0.5, 0.9 must not invent any subject
    let ordinary = [
        "be calm", "half fit", "half fig", "a comic", "the core", "an essay", "echo", "path", "fun day",
        "purpose", "mother", "baby", "become", "becoming", "calm down", "stay calm", "come back", "come on",
        "by calm", "bee calm", "big cup", "pack up", "back home", "back up", "pick up", "peacock", "beacon",
        "become a nurse", "comic book", "comedy show", "common sense", "comment below", "come to class",
        "eco bag", "economy class", "second floor", "icon pack", "acorn tree", "beacon light",
        "epic fail", "epics book", "ethic code", "ethnic food", "attic room", "static shock", "exotic fruit",
        "fat fit", "bath tub", "math test", "fast food", "flat tire", "past week", "last week", "part time",
        "fit check", "profit margin", "outfit today", "perfect score", "pet shop", "path to home",
        "fun time", "fund drive", "funny joke", "founder day", "found out", "phone call", "phone screen",
        "hand wash", "headache", "healthy food", "health check", "health center", "wealth gap", "stealth mode",
        "head start", "heavy rain", "help me", "held back", "heart rate", "heat wave", "read book",
        "micro wave", "micro scope", "micro phone", "macro lens", "market day", "mirror lake", "miracle",
        "mini map", "minor issue", "my car", "my core", "make sure", "main gate", "main road",
        "an apple", "a knife", "a nap", "and a fee", "any fee", "anna went home", "a navy blue",
        "art room", "art show", "part of me", "smart phone", "cart full", "start now", "start up",
        "logic gate", "magic trick", "tragic news", "basic math", "music class", "public park",
        "self care", "myself", "yourself", "shelf life", "use self", "useful tip", "useless app",
        "ten feet", "the fan", "then find", "two friends", "too far", "fine art", "tiny fish",
        "my mom went", "many more words", "more money", "most months", "move on", "modern world",
        "purposely done", "purple bag", "pure water", "poor signal", "personally", "community park",
        "research tip", "assessment day", "education week", "communication skill", "economics book",
        "nursing bag", "study group", "group chat", "meeting room", "lunch break", "coffee shop",
        "bus stop", "train ride", "walk home", "clean desk", "wash clothes", "cook dinner", "sleep early",
        "wake up", "drink water", "take notes", "print paper", "buy pen", "bring bag", "wear shoes",
        "good morning", "good night", "thank you", "see you tomorrow", "call my sister", "text my friend",
        "email the office", "check the schedule", "pay the bill", "visit the clinic", "wait outside",
        "sit down", "stand up", "open the door", "close the window", "turn off the light", "charge my phone"
    ]
    let allNames = Term.standard.flatMap(\.subjects).flatMap { [$0.name] + $0.short }
        .filter { !Hearing.words.contains($0.lowercased()) }
        .map { $0.lowercased() }
    var leaked: [String] = []
    for phrase in ordinary {
        for sure in [0.3, 0.5, 0.9] {
            let ws = phrase.split(separator: " ").map { Word(text: String($0), sure: sure) }
            let out = v.read(ws).lowercased()
            if out != phrase.lowercased() {
                for n in allNames where out.contains(n) && !phrase.lowercased().contains(n) {
                    leaked.append("\(phrase) @\(sure) -> \(out)")
                    break
                }
            }
        }
    }
    expect("no ordinary phrase becomes a subject (\(leaked.prefix(5).joined(separator: "; ")))", leaked.isEmpty)
}
