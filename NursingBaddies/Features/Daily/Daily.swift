import Foundation

// Pure planning logic and serial scheduling core for the optional daily reminder.
struct PlannedReminder: Equatable {
    let id: String
    let dateComponents: DateComponents
    let title: String
    let body: String
}

protocol ReminderCenter: AnyObject {
    func pendingIDs() async -> [String]
    func remove(ids: [String])
    func add(_ reminder: PlannedReminder) async
}

// Remembers when a request for today was actually added and for which hour.
struct ScheduledToday: Equatable {
    let day: String
    let hour: Int
}

// Serializes every clear and refresh so an older task can never overwrite a newer one or survive Off.
@MainActor final class ReminderScheduler {
    private let center: ReminderCenter
    private var generation = 0
    private var tail: Task<Void, Never>?
    private(set) var inFlight = 0
    var onCleared: (() -> Void)?
    var onReplaced: (([PlannedReminder]) -> Void)?

    init(center: ReminderCenter) { self.center = center }

    func clear() {
        generation += 1
        enqueue { [weak self] in
            guard let self else { return }
            let old = await self.center.pendingIDs().filter { $0.hasPrefix(Daily.prefix) }
            if !old.isEmpty { self.center.remove(ids: old) }
            self.onCleared?()
        }
    }

    func replace(_ makePlan: @escaping () -> [PlannedReminder]) {
        generation += 1
        let gen = generation
        enqueue { [weak self] in
            guard let self, gen == self.generation else { return }
            let old = await self.center.pendingIDs().filter { $0.hasPrefix(Daily.prefix) }
            guard gen == self.generation else { return }
            if !old.isEmpty { self.center.remove(ids: old) }
            let planned = makePlan()
            var added: [PlannedReminder] = []
            for p in planned {
                guard gen == self.generation else { return }
                await self.center.add(p)
                added.append(p)
            }
            if gen == self.generation { self.onReplaced?(added) }
        }
    }

    func waitAll() async {
        while let current = tail {
            await current.value
            if current == tail { break }
        }
    }

    private func enqueue(_ body: @escaping @MainActor () async -> Void) {
        let prev = tail
        inFlight += 1
        let next = Task { @MainActor [weak self] in
            await prev?.value
            await body()
            self?.inFlight -= 1
        }
        tail = next
    }
}

enum Daily {
    static let hourKey = "dailyReminderHour"
    static let sentDayKey = "dailyReminderSentDay"
    static let sentHourKey = "dailyReminderSentHour"
    static let prefix = "daily.reminder."
    static let hours = Array(6...22)
    static let horizon = 14
    private static let maxNamed = 3
    private static let maxBody = 240

    // Skip today only if a request that was actually added for today has already reached its fire hour.
    static func skipDay(scheduled: ScheduledToday?, now: Date, calendar: Calendar = .current) -> String? {
        guard let scheduled else { return nil }
        let today = dayStamp(now, calendar: calendar)
        guard scheduled.day == today else { return nil }
        var fire = calendar.dateComponents([.year, .month, .day], from: now)
        fire.hour = scheduled.hour; fire.minute = 0; fire.second = 0
        if let f = calendar.date(from: fire), f <= now { return today }
        return nil
    }

    // When clearing pending requests, keep today's record only if its scheduled hour already passed.
    static func afterClear(scheduled: ScheduledToday?, now: Date, calendar: Calendar = .current) -> ScheduledToday? {
        skipDay(scheduled: scheduled, now: now, calendar: calendar) != nil ? scheduled : nil
    }

    static func hourLabel(_ hour: Int) -> String {
        let h = ((hour - 1) % 12) + 1
        return "\(h):00 \(hour < 12 ? "AM" : "PM")"
    }

    static func dayStamp(_ date: Date, calendar: Calendar = .current) -> String {
        let ymd = calendar.dateComponents([.year, .month, .day], from: date)
        let y = ymd.year ?? 0, m = ymd.month ?? 0, d = ymd.day ?? 0
        if (0...9999).contains(y), (1...12).contains(m), (1...31).contains(d) { return stampASCII(y, m, d) }
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    struct Buckets {
        let late: [Work]
        let today: [Work]
        let tomorrow: [Work]
        let early: [Work]
    }

    static func classify(items: [Work], lead: [String: Int], targetYMD: DateComponents, calendar: Calendar) -> Buckets {
        let opened = items.filter { !$0.done }.sorted(by: Store.sooner)
        var late: [Work] = [], today: [Work] = [], tomorrow: [Work] = [], early: [Work] = []
        for w in opened {
            guard let due = w.due else { continue }
            let d = daysBetween(from: targetYMD, to: due, calendar: calendar)
            let wLead = w.lead ?? lead[w.type] ?? 2
            if d < 0 { late.append(w) }
            else if d == 0 { today.append(w) }
            else if d == 1 { tomorrow.append(w) }
            else if w.status == "Not Started", d <= wLead { early.append(w) }
        }
        return Buckets(late: late, today: today, tomorrow: tomorrow, early: early)
    }

    // Howard Hinnant's days_from_civil: exact Gregorian calendar-day difference, unaffected by DST
    @inline(__always) private static func civilDay(_ y: Int, _ m: Int, _ d: Int) -> Int {
        let yr = y - (m <= 2 ? 1 : 0)
        let era = (yr >= 0 ? yr : yr - 399) / 400
        let yoe = yr - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    static func plan(items: [Work], lead: [String: Int], terms: [Term], now: Date, hour: Int, calendar: Calendar = .current, skipDay: String? = nil) -> [PlannedReminder] {
        guard hours.contains(hour) else { return [] }
        let startDay = calendar.startOfDay(for: now)
        let opened = Store.sortOpened(items)
        let isGregorian = calendar.identifier == .gregorian

        struct Prepared { let work: Work; let dueCivil: Int; let dueDate: Date?; let wLead: Int }
        var dueItems: [Prepared] = []
        dueItems.reserveCapacity(opened.count)
        for w in opened {
            guard let due = w.due else { continue }
            let dueYMD = cal.dateComponents([.year, .month, .day], from: due)
            let wLead = w.lead ?? lead[w.type] ?? 2
            if isGregorian, let y = dueYMD.year, let m = dueYMD.month, let d = dueYMD.day {
                dueItems.append(Prepared(work: w, dueCivil: civilDay(y, m, d), dueDate: nil, wLead: wLead))
            } else {
                dueItems.append(Prepared(work: w, dueCivil: 0, dueDate: calendar.date(from: dueYMD), wLead: wLead))
            }
        }

        // Precompute short subject names once per plan() instead of scanning terms per item per day
        var shortMap: [Int: [String: String]] = [:]
        // Backwards, so the first of two alike counts
        for t in terms.reversed() {
            var map: [String: String] = [:]
            for s in t.subjects.reversed() where s.name.count > 15 {
                map[s.name] = s.short.last.flatMap { $0.isEmpty ? nil : $0.raised }
            }
            shortMap[t.id] = map
        }

        var result: [PlannedReminder] = []
        result.reserveCapacity(horizon)
        for offset in 0..<horizon {
            guard let target = calendar.date(byAdding: .day, value: offset, to: startDay) else { continue }
            let ymd = calendar.dateComponents([.year, .month, .day], from: target)
            let y = ymd.year ?? 0, m = ymd.month ?? 0, d = ymd.day ?? 0
            let stamp = (0...9999).contains(y) && (1...12).contains(m) && (1...31).contains(d) ? stampASCII(y, m, d) : String(format: "%04d-%02d-%02d", y, m, d)

            // Floating local time: omit calendar and timeZone so travelling shifts the wall clock cleanly
            var comps = DateComponents()
            comps.year = ymd.year
            comps.month = ymd.month
            comps.day = ymd.day
            comps.hour = hour
            comps.minute = 0
            comps.second = 0

            if offset == 0 {
                if stamp == skipDay { continue }
                var local = comps; local.calendar = calendar; local.timeZone = calendar.timeZone
                if let fire = calendar.date(from: local), fire <= now { continue }
            }

            var late: [Work] = [], today: [Work] = [], tomorrow: [Work] = [], early: [Work] = []
            if isGregorian {
                let targetCivil = civilDay(y, m, d)
                for p in dueItems {
                    let diff = p.dueCivil - targetCivil
                    if diff < 0 { late.append(p.work) }
                    else if diff == 0 { today.append(p.work) }
                    else if diff == 1 { tomorrow.append(p.work) }
                    else if p.work.status == "Not Started", diff <= p.wLead { early.append(p.work) }
                }
            } else {
                let targetDate = calendar.date(from: ymd)
                for p in dueItems {
                    let diff: Int
                    if let a = targetDate, let b = p.dueDate {
                        diff = calendar.dateComponents([.day], from: a, to: b).day ?? 0
                    } else { diff = 0 }
                    if diff < 0 { late.append(p.work) }
                    else if diff == 0 { today.append(p.work) }
                    else if diff == 1 { tomorrow.append(p.work) }
                    else if p.work.status == "Not Started", diff <= p.wLead { early.append(p.work) }
                }
            }
            guard !today.isEmpty || !late.isEmpty || !tomorrow.isEmpty || !early.isEmpty else { continue }
            let title = makeTitle(dueToday: today.count, late: late.count, tomorrow: tomorrow.count, early: early.count)
            let body = makeBody(dueToday: today, late: late, tomorrow: tomorrow, early: early, shortMap: shortMap)
            result.append(PlannedReminder(id: prefix + stamp, dateComponents: comps, title: title, body: body))
        }
        return result
    }

    // Compute whole-day difference from year/month/day components so DST shifts never alter a day count
    private static func daysBetween(from targetYMD: DateComponents, to due: Date, calendar: Calendar) -> Int {
        let dueYMD = cal.dateComponents([.year, .month, .day], from: due)
        guard let a = calendar.date(from: targetYMD), let b = calendar.date(from: dueYMD) else { return 0 }
        return calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    private static func makeTitle(dueToday: Int, late: Int, tomorrow: Int, early: Int) -> String {
        if dueToday > 0 { return "\(spelled(dueToday).raised) \(dueToday == 1 ? "deadline" : "deadlines") today" }
        if late > 0 { return "\(spelled(late).raised) late \(late == 1 ? "deadline" : "deadlines")" }
        if tomorrow > 0 { return "\(spelled(tomorrow).raised) \(tomorrow == 1 ? "deadline" : "deadlines") tomorrow" }
        return "\(spelled(early).raised) to start early"
    }

    private static func makeBody(dueToday: [Work], late: [Work], tomorrow: [Work], early: [Work], shortMap: [Int: [String: String]]) -> String {
        var parts: [String] = []
        if !dueToday.isEmpty {
            parts.append(describeList(dueToday, shortMap: shortMap, detailed: true))
        }
        if !late.isEmpty {
            if dueToday.isEmpty {
                parts.append(describeList(late, shortMap: shortMap, detailed: true))
            } else {
                parts.append("Late: \(nameList(late))")
            }
        }
        if !tomorrow.isEmpty {
            parts.append("Tomorrow: \(nameList(tomorrow))")
        }
        if !early.isEmpty {
            parts.append("\(early.count) can be started early")
        }
        let text = parts.joined(separator: ". ") + "."
        if text.count <= maxBody { return text }
        let cut = text.prefix(maxBody - 3)
        if let space = cut.lastIndex(of: " ") { return String(cut[..<space]).trimmingCharacters(in: CharacterSet(charactersIn: "., ")) + "..." }
        return String(cut) + "..."
    }

    private static func describeList(_ items: [Work], shortMap: [Int: [String: String]], detailed: Bool) -> String {
        let shown = items.prefix(maxNamed).map { detailed ? describe($0, shortMap: shortMap) : $0.heading }
        let rest = items.count - shown.count
        var s = shown.joined(separator: ". ")
        if rest > 0 { s += ", and \(spelled(rest)) more" }
        return s
    }

    private static func nameList(_ items: [Work]) -> String {
        let shown = items.prefix(maxNamed).map(\.heading)
        let rest = items.count - shown.count
        var s = shown.joined(separator: ", ")
        if rest > 0 { s += ", and \(spelled(rest)) more" }
        return s
    }

    private static func describe(_ w: Work, shortMap: [Int: [String: String]]) -> String {
        let subject = w.subject.isEmpty ? "" : (shortMap[w.term]?[w.subject] ?? w.subject)
        return [w.heading, subject, w.time].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private static func spelled(_ n: Int) -> String { Store.spelled(n) }
}
