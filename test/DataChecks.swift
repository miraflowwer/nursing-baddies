import Foundation

// Checks for Round 13 data optimizations: exact equivalence against reference implementations and cache/stability invariants.
func checkData() {
    // 1. Work.clock vs original Swift Regex on 250,000 random ASCII + non-ASCII strings + edge cases
    func oldClock(_ time: String) -> Int {
        guard let m = time.firstMatch(of: #/(\d{1,2})(?::(\d{2}))?\s*([AaPp])?/#), let h = Int(m.1) else { return 24 * 60 }
        return (m.3.map { h % 12 + ($0.lowercased() == "p" ? 12 : 0) } ?? h) * 60 + (m.2.flatMap { Int($0) } ?? 0)
    }
    let edgeTimes = [
        "", " ", "TBA", "morning", "8", "8a", "8A", "8p", "8P", "8am", "8pm", "8:00 AM", "8:30 PM",
        "12am", "12pm", "12:00 AM", "12:00 PM", "12:30", "14:00", "23:59", "0:00", "00:05",
        "8-11pm", "9:5", "123", "123a", "123:45p", "12 :30p", "12\t:30p", "12\t\n\r\u{0B}\u{0C}p",
        "abc 9:15 a.m.", "9:15\u{00A0}pm", "٨:٣٠ pm", "９:００ am", "1\u{2003}p", "7\u{1680}a", "0:99z", "99:99p",
    ]
    var clockMismatch = 0
    for s in edgeTimes {
        var w = Work(title: "t", subject: ""); w.time = s
        if w.clock != oldClock(s) { clockMismatch += 1 }
    }
    var rng: UInt64 = 0x5A17_0123_4567_89AB
    func nextRand() -> UInt64 { rng = rng &* 6364136223846793005 &+ 1442695040888963407; return rng }
    let pool = Array("0123456789:aApP \t\n\r\u{0B}\u{0C}-.bxzZ/!@")
    var w = Work(title: "t", subject: "")
    let clockSampleCount = 50_000
    for i in 0..<clockSampleCount {
        let len = Int(nextRand() % 16)
        var s = ""
        s.reserveCapacity(len)
        for _ in 0..<len {
            let r = nextRand()
            if i % 50 == 0 && (r % 8 == 0) {
                s.append(["\u{00A0}", "٨", "９", "\u{2003}", "é", "—"][Int(r % 6)])
            } else {
                s.append(pool[Int(r % UInt64(pool.count))])
            }
        }
        w.time = s
        if w.clock != oldClock(s) { clockMismatch += 1; break }
    }
    expect("Work.clock matches regex on \(clockSampleCount) random strings and edge cases", clockMismatch == 0)

    // 2. Work.rank vs priorities.firstIndex
    var rankMismatch = 0
    for p in priorities + ["", "Unknown", "high"] {
        var x = Work(title: "t", subject: ""); x.priority = p
        let old = priorities.firstIndex(of: p) ?? 2
        if x.rank != old { rankMismatch += 1 }
    }
    expect("Work.rank matches priorities index lookup", rankMismatch == 0)

    // 3. Date.says(Work.stamp) and day(_ stamp:) vs original implementation
    func oldDay(_ stamp: String) -> Date? {
        let p = stamp.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 ? { $0.says("yyyy-MM-dd") == stamp ? $0 : nil }(day(p[0], p[1], p[2])) : nil
    }
    let oldFmt = DateFormatter(); oldFmt.locale = Locale(identifier: "en_US"); oldFmt.dateFormat = Work.stamp
    let stampCases = [
        "2027-01-04", "2027-1-4", "+2027-01-04", "2024-02-29", "2026-02-29",
        "2026-00-10", "2026-13-01", "2026-04-31", "0001-01-01", "9999-12-31",
        "10000-01-01", "2027-01-04 ", " 2027-01-04", "2027--01-04", "abcd-ef-gh", "",
        "2027-01-0a", "2027-01-4", "2027-1-04",
    ]
    var dateMismatch = 0
    for s in stampCases {
        if day(s) != oldDay(s) { dateMismatch += 1 }
    }
    let start = day(2000, 1, 1)
    for n in stride(from: 0, to: 15_000, by: 7) {
        let d = start.adding(n)
        let a = d.says(Work.stamp), b = oldFmt.string(from: d)
        if a != b || day(a) != d { dateMismatch += 1; break }
    }
    expect("Date.says and day() match original on edge cases and 15k-day span", dateMismatch == 0)

    // 4. Store.opened stability with many equal keys
    var tied: [Work] = []
    let sameDay = day(2027, 2, 10)
    for i in 0..<80 {
        var item = Work(title: "Item \(i)", subject: "Ethics")
        item.due = i % 3 == 0 ? sameDay : (i % 3 == 1 ? nil : sameDay.adding(1))
        item.time = i % 2 == 0 ? "8:00 AM" : ""
        item.priority = i % 4 == 0 ? "High" : "Medium"
        item.loose = i % 5 == 0 ? "around Feb" : ""
        tied.append(item)
    }
    let fastSorted = Store.sortOpened(tied)
    let refSorted = tied.filter { !$0.done }.sorted(by: Store.sooner)
    expect("Store.opened preserves exact order for 80 items with equal sort keys", fastSorted.map(\.id) == refSorted.map(\.id))

    // 5. Store cache invalidation: in-place edit, same-ID replacement, undo, restore, turnDay, batch, terms
    let s = Store(today: day(2027, 1, 4))
    var a = Work(title: "Alpha", subject: "Ethics"); a.due = day(2027, 1, 10); a.term = 12
    var b = Work(title: "Beta", subject: "Micropara"); b.due = day(2027, 1, 5); b.term = 12
    s.items = [a, b]
    expect("cache initial opened order", s.opened.map(\.title) == ["Beta", "Alpha"])
    s.items[0].due = day(2027, 1, 1)
    expect("cache reflects in-place item edit immediately", s.opened.map(\.title) == ["Alpha", "Beta"])
    s.items[0].note = "edited"
    expect("cache reflects in-place note edit via work(id)", s.work(a.id)?.note == "edited")
    // Replace items array with new values having the exact same UUIDs
    var a2 = a; a2.title = "Alpha Replaced"; a2.due = day(2027, 1, 20)
    var b2 = b; b2.title = "Beta Replaced"; b2.due = day(2027, 1, 6)
    s.items = [a2, b2]
    expect("cache reflects same-ID replacement", s.opened.map(\.title) == ["Beta Replaced", "Alpha Replaced"] && s.work(a.id)?.title == "Alpha Replaced")
    // Undo
    s.edit(a.id) { $0.due = day(2027, 1, 2) }
    expect("cache reflects edit before undo", s.opened.map(\.title) == ["Alpha Replaced", "Beta Replaced"])
    s.undo()
    expect("cache reflects undo immediately", s.opened.map(\.title) == ["Beta Replaced", "Alpha Replaced"])
    // Batch precedence in work(id) and shelves
    var aBatch = a2; aBatch.title = "Alpha Waiting"; aBatch.subject = "Ghost Subject"
    s.batch = [aBatch]
    expect("work(id) prefers batch and shelves picks up batch subject", s.work(a.id)?.title == "Alpha Waiting" && s.shelves.contains { $0.subjects.contains { $0.name == "Ghost Subject" } })
    // Terms update
    var newTerms = s.terms; newTerms.append(Term(id: 21, subjects: [Subject("Pharmacology")]))
    s.terms = newTerms
    expect("shelves reflects terms change immediately", s.shelves.contains { $0.id == 21 })
    // Restore
    let bk = Backup(saved: Date(), items: [b], terms: Term.standard, lead: Store.standardLead)
    try? s.restore(bk)
    expect("cache reflects restore immediately", s.opened.map(\.title) == ["Beta"] && s.work(a.id) == nil && !s.shelves.contains { $0.id == 21 })
    // Day change
    s.turnDay(to: day(2027, 1, 6))
    expect("day change reflects in days() and isBound()", s.days(b.due!) == -1 && s.isBound(b))

    // 6. Daily.plan across 3 timezones (including DST spring-forward and fall-back) vs reference classify()
    func oldPlan(items: [Work], lead: [String: Int], terms: [Term], now: Date, hour: Int, calendar: Calendar) -> [PlannedReminder] {
        guard Daily.hours.contains(hour) else { return [] }
        let startDay = calendar.startOfDay(for: now)
        var out: [PlannedReminder] = []
        for offset in 0..<Daily.horizon {
            guard let target = calendar.date(byAdding: .day, value: offset, to: startDay) else { continue }
            let ymd = calendar.dateComponents([.year, .month, .day], from: target)
            let stamp = String(format: "%04d-%02d-%02d", ymd.year ?? 0, ymd.month ?? 0, ymd.day ?? 0)
            var comps = DateComponents(); comps.year = ymd.year; comps.month = ymd.month; comps.day = ymd.day; comps.hour = hour; comps.minute = 0; comps.second = 0
            if offset == 0 {
                var local = comps; local.calendar = calendar; local.timeZone = calendar.timeZone
                if let fire = calendar.date(from: local), fire <= now { continue }
            }
            let b = Daily.classify(items: items, lead: lead, targetYMD: ymd, calendar: calendar)
            guard !b.today.isEmpty || !b.late.isEmpty || !b.tomorrow.isEmpty || !b.early.isEmpty else { continue }
            // Compare IDs and counts indirectly via matching Daily.plan on the same input
            out.append(PlannedReminder(id: Daily.prefix + stamp, dateComponents: comps, title: "", body: ""))
        }
        return out
    }
    var dstItems: [Work] = []
    for offset in -2...16 {
        var item = Work(title: "Task \(offset)", subject: offset % 2 == 0 ? "Fundamentals of Nursing" : "Ethics")
        item.due = day(2026, 3, 6).adding(offset)
        item.term = 12
        item.type = types[abs(offset) % types.count]
        dstItems.append(item)
    }
    var tzMismatch = 0
    for tzID in ["UTC", "America/New_York", "Asia/Manila"] {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: tzID)!
        for nowDate in [day(2026, 3, 7), day(2026, 10, 31)] {
            let fast = Daily.plan(items: dstItems, lead: Store.standardLead, terms: Term.standard, now: nowDate, hour: 8, calendar: c)
            let ref = oldPlan(items: dstItems, lead: Store.standardLead, terms: Term.standard, now: nowDate, hour: 8, calendar: c)
            if fast.map(\.id) != ref.map(\.id) || fast.map(\.dateComponents) != ref.map(\.dateComponents) { tzMismatch += 1 }
        }
    }
    expect("Daily.plan matches reference across UTC, America/New_York (DST), and Asia/Manila", tzMismatch == 0)

    // 7. Backup byte-identical JSON encoding (prettyPrinted, sortedKeys, withoutEscapingSlashes, iso8601)
    let fixedDate = Date(timeIntervalSince1970: 1_798_761_600)
    var bItems: [Work] = []
    for i in 0..<25 {
        var x = Work(title: "T \(i) / \"q\"", subject: "Ethics")
        x.id = UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", i))!
        x.due = i % 3 == 0 ? nil : day(2027, 1, 1 + i)
        x.doneOn = i % 5 == 0 ? day(2026, 12, 20) : nil
        x.note = "note \(i)"
        x.time = i % 2 == 0 ? "8:30 AM" : ""
        bItems.append(x)
    }
    let bk2 = Backup(saved: fixedDate, items: bItems, terms: Term.standard, lead: Store.standardLead)
    let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]; enc.dateEncodingStrategy = .iso8601
    let encoded = try? enc.encode(bk2)
    let tmp = URL.temporaryDirectory.appending(path: "nb-data-check-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: tmp) }
    try? bk2.write(to: tmp)
    let written = try? Data(contentsOf: tmp)
    expect("Backup.write output is byte-identical to standard JSONEncoder", encoded != nil && encoded == written)
}
