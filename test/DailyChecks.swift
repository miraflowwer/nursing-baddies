import Foundation

// Slow fake ReminderCenter for testing serial replacement and Off races
final class FakeReminderCenter: ReminderCenter {
    var stored: [PlannedReminder] = []
    var addDelayNs: UInt64 = 0
    var removeCalls = 0
    var addCalls = 0
    var onAddStart: ((PlannedReminder) -> Void)?

    func pendingIDs() async -> [String] { stored.map(\.id) }
    func remove(ids: [String]) {
        removeCalls += 1
        let set = Set(ids)
        stored.removeAll { set.contains($0.id) }
    }
    func add(_ reminder: PlannedReminder) async {
        addCalls += 1
        onAddStart?(reminder)
        if addDelayNs > 0 { try? await Task.sleep(nanoseconds: addDelayNs) }
        stored.append(reminder)
    }
}

private struct SeededRNG {
    var state: UInt64 = 0x123456789ABCDEF0
    mutating func next() -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Int((state >> 33) & 0x7FFFFFFF)
    }
}

func checkDaily() {
    let tz = TimeZone(identifier: "UTC")!
    var c = Calendar(identifier: .gregorian)
    c.timeZone = tz
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 7, _ min: Int = 0) -> Date {
        c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    func item(_ title: String, _ subject: String = "Ethics", due: Date? = nil, time: String = "", status: String = "Not Started", type: String = "", loose: String = "", lead: Int? = nil) -> Work {
        var w = Work(title: title, subject: subject)
        w.due = due; w.time = time; w.status = status; w.type = type; w.loose = loose; w.lead = lead
        return w
    }
    let lead = Store.standardLead, terms = Term.standard

    // Off or invalid hour
    let dec31 = at(2026, 12, 31, 7, 0)
    expect("daily: off hour returns nothing", Daily.plan(items: [item("Quiz", due: at(2026, 12, 31, 0, 0))], lead: lead, terms: terms, now: dec31, hour: 0, calendar: c).isEmpty)
    expect("daily: hour below 6 returns nothing", Daily.plan(items: [item("Quiz", due: at(2026, 12, 31, 0, 0))], lead: lead, terms: terms, now: dec31, hour: 5, calendar: c).isEmpty)
    expect("daily: hour above 22 returns nothing", Daily.plan(items: [item("Quiz", due: at(2026, 12, 31, 0, 0))], lead: lead, terms: terms, now: dec31, hour: 23, calendar: c).isEmpty)

    // One due today, time not yet passed (also shows as late on following days in the 14-day horizon)
    let one = Daily.plan(items: [item("Quiz", "Fundamentals of Nursing", due: day(2026, 12, 31), time: "8:00 AM")], lead: lead, terms: terms, now: at(2026, 12, 31, 7, 59), hour: 8, calendar: c)
    expect("daily: one due today schedules today", one.count == 14 && one[0].id == "daily.reminder.2026-12-31")
    says("daily: one due today title", one.first?.title, "One deadline today")
    expect("daily: one due today body names title, short subject and time", one.first?.body.contains("Quiz, Funda, 8:00 AM") == true)
    // Point 5: floating local time (calendar and timeZone must be nil)
    expect("daily: date components are floating local time", one.first?.dateComponents.year == 2026 && one.first?.dateComponents.month == 12 && one.first?.dateComponents.day == 31 && one.first?.dateComponents.hour == 8 && one.first?.dateComponents.minute == 0 && one.first?.dateComponents.timeZone == nil && one.first?.dateComponents.calendar == nil)

    // Time already passed skips today, keeps tomorrow+
    let passed = Daily.plan(items: [item("Today quiz", due: day(2026, 12, 31)), item("Next quiz", due: day(2027, 1, 2))], lead: lead, terms: terms, now: at(2026, 12, 31, 8, 0), hour: 8, calendar: c)
    expect("daily: exact fire time skips today", !passed.contains { $0.id == "daily.reminder.2026-12-31" })
    let jan1 = passed.first { $0.id == "daily.reminder.2027-01-01" }
    expect("daily: day after passed item marks it late", jan1 != nil && jan1!.title == "One late deadline" && jan1!.body.contains("Today quiz") && jan1!.body.contains("Tomorrow: Next quiz"))

    // Point 3 / B: only mark today notified if a request for today was actually added AND its time has passed
    // 1. Chosen at 10 AM for 8 AM (nothing scheduled for today), then changed to 11 AM -> must still fire at 11 AM
    let chosenAt10For8: ScheduledToday? = nil
    expect("daily B1: 10 AM choosing 8 AM then 11 AM does not skip today", Daily.skipDay(scheduled: chosenAt10For8, now: at(2026, 12, 31, 10, 5), calendar: c) == nil)
    let plan11 = Daily.plan(items: [item("Evening quiz", due: day(2026, 12, 31))], lead: lead, terms: terms, now: at(2026, 12, 31, 10, 5), hour: 11, calendar: c, skipDay: Daily.skipDay(scheduled: chosenAt10For8, now: at(2026, 12, 31, 10, 5), calendar: c))
    expect("daily B1: 11 AM request is scheduled for today", plan11.contains { $0.id == "daily.reminder.2026-12-31" && $0.dateComponents.hour == 11 })

    // 2. Notified at 8 AM then choosing 21:00 -> skip today
    let sent8 = ScheduledToday(day: "2026-12-31", hour: 8)
    let skipAfter8 = Daily.skipDay(scheduled: sent8, now: at(2026, 12, 31, 9, 0), calendar: c)
    says("daily B2: notified at 8 AM skips today at 9 AM", skipAfter8, "2026-12-31")
    let skipped21 = Daily.plan(items: [item("Evening quiz", due: day(2026, 12, 31))], lead: lead, terms: terms, now: at(2026, 12, 31, 9, 0), hour: 21, calendar: c, skipDay: skipAfter8)
    expect("daily B2: choosing 21:00 skips today", !skipped21.contains { $0.id == "daily.reminder.2026-12-31" } && skipped21.contains { $0.id == "daily.reminder.2027-01-01" })

    // 3. Chosen at 7 AM for 8 AM, then changed at 7:30 AM to 9 AM -> fires at 9 AM
    let skipAt730 = Daily.skipDay(scheduled: sent8, now: at(2026, 12, 31, 7, 30), calendar: c)
    expect("daily B3: changing before 8 AM does not skip today", skipAt730 == nil)
    let plan9 = Daily.plan(items: [item("Morning quiz", due: day(2026, 12, 31))], lead: lead, terms: terms, now: at(2026, 12, 31, 7, 30), hour: 9, calendar: c, skipDay: skipAt730)
    expect("daily B3: rescheduled to 9 AM still fires today", plan9.contains { $0.id == "daily.reminder.2026-12-31" && $0.dateComponents.hour == 9 })

    // 4. Day without content leaves scheduled nil, so adding work later today still fires
    let emptyPlan = Daily.plan(items: [], lead: lead, terms: terms, now: at(2026, 12, 31, 7, 0), hour: 8, calendar: c)
    expect("daily B4: day without content has no today request", emptyPlan.isEmpty)
    expect("daily B4: later work at 10 AM still schedules for 11 AM", Daily.plan(items: [item("Added later", due: day(2026, 12, 31))], lead: lead, terms: terms, now: at(2026, 12, 31, 10, 0), hour: 11, calendar: c, skipDay: Daily.skipDay(scheduled: nil, now: at(2026, 12, 31, 10, 0), calendar: c)).contains { $0.id == "daily.reminder.2026-12-31" })

    // 5. Off then on again after notification -> skip today (kept because hour already passed)
    let keptAfterOff = Daily.afterClear(scheduled: sent8, now: at(2026, 12, 31, 9, 0), calendar: c)
    expect("daily B5: Off after fire hour keeps sent record", keptAfterOff == sent8)
    let clearedBeforeOff = Daily.afterClear(scheduled: sent8, now: at(2026, 12, 31, 7, 30), calendar: c)
    expect("daily B5: Off before fire hour clears sent record", clearedBeforeOff == nil)
    let reenabled = Daily.plan(items: [item("Evening quiz", due: day(2026, 12, 31))], lead: lead, terms: terms, now: at(2026, 12, 31, 9, 30), hour: 21, calendar: c, skipDay: Daily.skipDay(scheduled: keptAfterOff, now: at(2026, 12, 31, 9, 30), calendar: c))
    expect("daily B5: turning back On after notification skips today", !reenabled.contains { $0.id == "daily.reminder.2026-12-31" })

    // Keep skipped alias for em-dash check below
    let skipped = skipped21

    // Content computed as of THAT day: Wednesday due reads as late on Thursday
    let wed = day(2027, 1, 6)
    let wedPlan = Daily.plan(items: [item("Case study", "Ethics", due: wed)], lead: lead, terms: terms, now: at(2027, 1, 5, 6, 0), hour: 8, calendar: c)
    says("daily: tuesday sees wednesday as tomorrow", wedPlan.first { $0.id == "daily.reminder.2027-01-05" }?.title, "One deadline tomorrow")
    says("daily: wednesday sees wednesday as today", wedPlan.first { $0.id == "daily.reminder.2027-01-06" }?.title, "One deadline today")
    says("daily: thursday sees wednesday as late", wedPlan.first { $0.id == "daily.reminder.2027-01-07" }?.title, "One late deadline")
    expect("daily: horizon stops at 14 days", wedPlan.allSatisfy { $0.id <= "daily.reminder.2027-01-18" })

    // Point 6: tomorrow item is NOT also counted under "can be started early"
    let tmrwOnly = Daily.plan(items: [item("Quiz tomorrow", due: day(2027, 1, 5), lead: 5)], lead: lead, terms: terms, now: at(2027, 1, 4, 6, 0), hour: 8, calendar: c)
    let jan4Tmrw = tmrwOnly.first { $0.id == "daily.reminder.2027-01-04" }
    expect("daily: tomorrow item is not double-counted as start early", jan4Tmrw != nil && jan4Tmrw!.body.contains("Tomorrow: Quiz tomorrow") && !jan4Tmrw!.body.contains("started early"))

    // Point 6: In Progress item is NOT counted under start early; day with only In Progress gets no notification
    let onlyStarted = [item("Started paper", due: day(2027, 1, 25), status: "In Progress")]
    expect("daily: only in progress gets no notification", Daily.plan(items: onlyStarted, lead: lead, terms: terms, now: at(2027, 1, 4, 6, 0), hour: 8, calendar: c).isEmpty)

    // Many due today caps named items at three and adds "and <n> more"
    let five = (1...5).map { item("Task \($0)", "Ethics", due: day(2027, 1, 4)) }
    let jan4 = Daily.plan(items: five, lead: lead, terms: terms, now: at(2027, 1, 4, 6, 0), hour: 8, calendar: c).first { $0.id == "daily.reminder.2027-01-04" }
    says("daily: five due today title", jan4?.title, "Five deadlines today")
    expect("daily: five due today caps at three names", jan4?.body.contains("Task 1") == true && jan4?.body.contains("Task 3") == true && jan4?.body.contains("Task 4") == false && jan4?.body.contains("and two more") == true)

    // Loose dates and done items
    let ignored = [item("Done quiz", due: day(2027, 1, 4), status: "Passed"), item("Loose retdem", loose: "Around January 2027"), item("No date")]
    expect("daily: done and undated items produce no reminders", Daily.plan(items: ignored, lead: lead, terms: terms, now: at(2027, 1, 4, 6, 0), hour: 8, calendar: c).isEmpty)

    // On hold waits for its day, then becomes late after
    let hold = [item("Held quiz", due: day(2027, 1, 6), status: "On Hold", lead: 5)]
    let holdPlan = Daily.plan(items: hold, lead: lead, terms: terms, now: at(2027, 1, 4, 6, 0), hour: 8, calendar: c)
    expect("daily: on hold not shown as start early", !holdPlan.contains { $0.id == "daily.reminder.2027-01-04" })
    expect("daily: on hold shown tomorrow and on due day and late", holdPlan.contains { $0.id == "daily.reminder.2027-01-05" } && holdPlan.contains { $0.id == "daily.reminder.2027-01-06" } && holdPlan.contains { $0.id == "daily.reminder.2027-01-07" })

    // Month and year boundary + 14-day horizon exact check
    let yearItem = [item("New year exam", due: day(2027, 1, 13), lead: 0)]
    let yearPlan = Daily.plan(items: yearItem, lead: lead, terms: terms, now: at(2026, 12, 31, 6, 0), hour: 8, calendar: c)
    expect("daily: year boundary includes day 13 (Jan 13)", yearPlan.contains { $0.id == "daily.reminder.2027-01-13" } && yearPlan.contains { $0.id == "daily.reminder.2027-01-12" })
    let beyondItem = [item("Too far exam", due: day(2027, 1, 15), lead: 0)]
    expect("daily: horizon excludes day 14+ when nothing is due", Daily.plan(items: beyondItem, lead: lead, terms: terms, now: at(2026, 12, 31, 6, 0), hour: 8, calendar: c).isEmpty)

    // DST zone (America/New_York spring forward on 2027-03-14 & fall back on 2027-11-07)
    var ny = Calendar(identifier: .gregorian)
    ny.timeZone = TimeZone(identifier: "America/New_York")!
    let dstNow = ny.date(from: DateComponents(year: 2027, month: 3, day: 13, hour: 7, minute: 0))!
    let dstPlan = Daily.plan(items: [item("Spring exam", due: day(2027, 3, 15), lead: 0)], lead: lead, terms: terms, now: dstNow, hour: 8, calendar: ny)
    let mar14 = dstPlan.first { $0.id == "daily.reminder.2027-03-14" }
    let mar15 = dstPlan.first { $0.id == "daily.reminder.2027-03-15" }
    expect("daily: DST spring forward keeps floating wall hour and offsets", mar14?.title == "One deadline tomorrow" && mar14?.dateComponents.hour == 8 && mar14?.dateComponents.timeZone == nil && mar15?.title == "One deadline today" && mar15?.dateComponents.hour == 8)

    let fallNow = ny.date(from: DateComponents(year: 2027, month: 11, day: 6, hour: 7, minute: 0))!
    let fallPlan = Daily.plan(items: [item("Autumn exam", due: day(2027, 11, 8), lead: 0)], lead: lead, terms: terms, now: fallNow, hour: 9, calendar: ny)
    expect("daily: DST fall back keeps floating wall hour and offsets", fallPlan.first { $0.id == "daily.reminder.2027-11-07" }?.title == "One deadline tomorrow" && fallPlan.first { $0.id == "daily.reminder.2027-11-08" }?.title == "One deadline today" && fallPlan.allSatisfy { $0.dateComponents.hour == 9 && $0.dateComponents.timeZone == nil })

    // Point 7: randomized parity check comparing Daily.classify against a Store whose today is that day
    var rng = SeededRNG()
    let poolStatuses = ["Not Started", "In Progress", "On Hold", "Passed"]
    let poolTypes = ["", "Test", "Exam", "Retdem", "Project", "Assignment"]
    let randomItems: [Work] = (0..<120).map { i in
        let offset = (rng.next() % 30) - 5
        let due: Date? = (rng.next() % 6 == 0) ? nil : day(2027, 1, 1).adding(offset)
        let st = poolStatuses[rng.next() % poolStatuses.count]
        let tp = poolTypes[rng.next() % poolTypes.count]
        let ld: Int? = (rng.next() % 3 == 0) ? (rng.next() % 8) : nil
        return item("Item \(i)", due: due, status: st, type: tp, lead: ld)
    }
    var parityOK = true
    for dayOff in [0, 1, 3, 7, 13] {
        let target = day(2027, 1, 1).adding(dayOff)
        let targetYMD = cal.dateComponents([.year, .month, .day], from: target)
        let store = Store(today: target)
        store.items = randomItems; store.lead = lead
        let got = Daily.classify(items: randomItems, lead: lead, targetYMD: targetYMD, calendar: cal)
        let wantLate = store.opened.filter { $0.due.map { store.days($0) < 0 } ?? false }.map(\.id)
        let wantToday = store.opened.filter { $0.due.map { store.days($0) == 0 } ?? false }.map(\.id)
        let wantTomorrow = store.opened.filter { $0.due.map { store.days($0) == 1 } ?? false }.map(\.id)
        let wantEarly = store.opened.filter { w in store.isEarly(w) && w.status == "Not Started" && (w.due.map { store.days($0) >= 2 } ?? false) }.map(\.id)
        if got.late.map(\.id) != wantLate || got.today.map(\.id) != wantToday || got.tomorrow.map(\.id) != wantTomorrow || got.early.map(\.id) != wantEarly {
            parityOK = false; break
        }
    }
    expect("daily: randomized parity with Store matches across days", parityOK)

    // No em-dashes in any generated text
    expect("daily: no em-dashes in reminder text", (one + passed + skipped + wedPlan + holdPlan + dstPlan).allSatisfy { !$0.title.contains("\u{2014}") && !$0.body.contains("\u{2014}") })

    // Hour helpers & backup isolation
    says("daily: hour 6 label", Daily.hourLabel(6), "6:00 AM")
    says("daily: hour 12 label", Daily.hourLabel(12), "12:00 PM")
    says("daily: hour 22 label", Daily.hourLabel(22), "10:00 PM")
    expect("daily: hour range 6...22", Daily.hours == Array(6...22))
    let store = Store(today: day(2026, 12, 31))
    let backupData = (try? JSONEncoder().encode(store.backup)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    expect("daily: backup does not contain reminder setting", !backupData.contains("dailyReminder") && !backupData.contains("reminderHour"))

    // Point 2: serial chain races with a slow fake ReminderCenter
    func runAsync(_ body: @MainActor @escaping () async -> Void) {
        var done = false
        Task { @MainActor in await body(); done = true }
        let deadline = Date().addingTimeInterval(5)
        while !done && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.01))
        }
        expect("daily: async race test finished", done)
    }

    runAsync {
        func mk(_ id: String) -> PlannedReminder {
            PlannedReminder(id: "daily.reminder.\(id)", dateComponents: DateComponents(year: 2027, month: 1, day: 1, hour: 8), title: id, body: id)
        }
        // Race 1: Off during adding must leave nothing stored
        let fake1 = FakeReminderCenter(); fake1.addDelayNs = 40_000_000
        let sched1 = ReminderScheduler(center: fake1)
        sched1.replace { [mk("2027-01-01"), mk("2027-01-02"), mk("2027-01-03")] }
        try? await Task.sleep(nanoseconds: 15_000_000)
        sched1.clear()
        await sched1.waitAll()
        expect("daily race: Off during adding leaves zero requests", fake1.stored.isEmpty)

        // Race 2: Off then quickly On must keep the new requests
        let fake2 = FakeReminderCenter(); fake2.addDelayNs = 20_000_000
        let sched2 = ReminderScheduler(center: fake2)
        sched2.replace { [mk("old-1")] }
        sched2.clear()
        sched2.replace { [mk("new-1"), mk("new-2")] }
        await sched2.waitAll()
        expect("daily race: Off then On keeps only new requests", fake2.stored.map(\.id) == ["daily.reminder.new-1", "daily.reminder.new-2"])

        // Race 3: Two quick changes keep only the latest
        let fake3 = FakeReminderCenter(); fake3.addDelayNs = 20_000_000
        let sched3 = ReminderScheduler(center: fake3)
        sched3.replace { [mk("first-1"), mk("first-2")] }
        try? await Task.sleep(nanoseconds: 10_000_000)
        sched3.replace { [mk("second-1")] }
        await sched3.waitAll()
        expect("daily race: two quick changes keep only latest", fake3.stored.map(\.id) == ["daily.reminder.second-1"])
    }
}
