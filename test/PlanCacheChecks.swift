import AppKit

func checkPlanCache() {
    let baseDay = day(2026, 12, 31)
    let g = Grid(width: 1200, height: 800)
    let loaded = try! Backup.read(URL(fileURLWithPath: "test/work.json"))

    func freshStore() -> Store {
        let s = Store(today: baseDay)
        s.terms = loaded.fullTerms
        s.items = loaded.fullItems
        s.page = .days
        return s
    }

    // 1. items (replacing an item with another of the same id)
    do {
        let s = freshStore()
        let target = s.now[0]
        let idx = s.items.firstIndex { $0.id == target.id }!
        let p0 = s.plan(g, Typed())
        var sameID = s.items[idx]
        sameID.title = "Renamed Same ID Deadline"; sameID.note = "Changed"
        s.items[idx] = sameID
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on items change with same id", p0 != p1)
    }

    // 2. batch
    do {
        let s = freshStore()
        let p0 = s.plan(g, Typed())
        var w = Work(title: "Batch Item", subject: "Ethics")
        w.due = baseDay.adding(2)
        s.batch = [w]
        let p1 = s.plan(g, Typed(ghosts: [w]))
        expect("plan cache invalidates on batch change", p0 != p1 && p1.edge != nil)
    }

    // 3. erased
    do {
        let s = freshStore()
        let target = s.items.first { !$0.done }!
        s.batch = [target]
        let t = Typed(ghosts: [target])
        let p0 = s.plan(g, t)
        s.erased = [target.id]
        let p1 = s.plan(g, t)
        expect("plan cache invalidates on erased change", p0 != p1 && p1.lines[target.id]?.cells.remark == Store.deleted.raised)
    }

    // 4. justAdded
    do {
        let s = freshStore()
        let target = s.items.first { $0.due == baseDay.adding(4) && !$0.done }!
        let p0 = s.plan(g, Typed())
        s.justAdded = [target.id]
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on justAdded change", p0 != p1)
    }

    // 5. terms
    do {
        let s = freshStore()
        s.page = .home
        let p0 = s.plan(g, Typed())
        var nextTerms = s.terms
        nextTerms.append(Term(id: 21, subjects: [Subject("Pharmacology")]))
        s.terms = nextTerms
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on terms change", p0 != p1)
    }

    // 6. lead
    do {
        let s = freshStore()
        var exam = Work(title: "Lead Test Exam", subject: "Ethics")
        exam.type = "Exam"
        exam.due = baseDay.adding(20)
        s.items.append(exam)
        let p0 = s.plan(g, Typed())
        s.lead["Exam"] = 30
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on lead change", p0 != p1)
    }

    // 7. today
    do {
        let s = freshStore()
        let p0 = s.plan(g, Typed())
        s.today = baseDay.adding(1)
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on today change", p0 != p1)
    }

    // 8. page
    do {
        let s = freshStore()
        let p0 = s.plan(g, Typed())
        s.page = .home
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on page change", p0 != p1)
    }

    // 9. unfolded
    do {
        let s = freshStore()
        s.tick(s.now[0]); s.settling = [:]; let p0 = s.plan(g, Typed()); s.unfolded = .done
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on unfolded change", p0 != p1)
    }

    // 10. open
    do {
        let s = freshStore()
        let target = s.now[0]
        s.unfolded = .day(target.due!)
        let p0 = s.plan(g, Typed())
        s.open = target.id
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on open change", p0 != p1 && p1.lines[target.id]?.form == .open)
    }

    // 11. shownDay
    do {
        let s = freshStore()
        s.page = .week
        let p0 = s.plan(g, Typed())
        s.shownDay = baseDay.adding(14)
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on shownDay change", p0 != p1)
    }

    // 12. year
    do {
        let s = freshStore()
        s.page = .home
        let p0 = s.plan(g, Typed())
        s.year = 2
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on year change", p0 != p1)
    }

    // 13. settling
    do {
        let s = freshStore()
        var w = s.now[0]
        let p0 = s.plan(g, Typed())
        w.title = "Settling Title Changed"; w.note = "Changed"
        s.settling = [w.id: w]
        let p1 = s.plan(g, Typed())
        expect("plan cache invalidates on settling change", p0 != p1)
    }

    // 14. talk == nil
    do {
        let s = freshStore()
        var w = Work(title: "Talk Item", subject: "Ethics")
        w.due = baseDay.adding(2)
        s.batch = [w]
        let t = Typed(ghosts: [w])
        let p0 = s.plan(g, t)
        s.talk = Talk(stage: .listening)
        let p1 = s.plan(g, t)
        expect("plan cache invalidates when talk becomes non-nil", p0 != p1)
        s.talk = nil
        let p2 = s.plan(g, t)
        expect("plan cache matches again when talk returns nil", p2 == p0)
    }

    // 15. aside
    do {
        let s = freshStore()
        var w = Work(title: "Aside Item", subject: "Ethics")
        w.due = baseDay.adding(2)
        s.batch = [w]
        let t = Typed(ghosts: [w])
        let p0 = s.plan(g, t)
        s.aside = Aside(here: [], left: ["something extra"])
        let p1 = s.plan(g, t)
        expect("plan cache invalidates on aside change", p0 != p1)
    }

    // 16. question
    do {
        let s = freshStore()
        var w = Work(title: "Q Item", subject: "Ethics")
        w.due = baseDay.adding(2)
        s.batch = [w]
        let t = Typed(ghosts: [w])
        let p0 = s.plan(g, t)
        s.question = "Which subject?"
        let p1 = s.plan(g, t)
        expect("plan cache invalidates on question change", p0 != p1 && p1.row(.new)?.says == "Which subject?")
    }

    // 17. understoodLast
    do {
        let s = freshStore()
        var w = Work(title: "U Item", subject: "Ethics")
        w.due = baseDay.adding(2)
        s.batch = [w]
        let t = Typed(ghosts: [w])
        let p0 = s.plan(g, t)
        s.understoodLast = "Added ethics quiz."
        let p1 = s.plan(g, t)
        expect("plan cache invalidates on understoodLast change", p0 != p1 && p1.row(.new)?.says == "Added ethics quiz.")
    }

    // 18. grid, typed, tall
    do {
        let s = freshStore()
        let p0 = s.plan(g, Typed())
        let p1 = s.plan(Grid(width: 900, height: 700), Typed())
        expect("plan cache invalidates on grid change", p0 != p1)
        let typed = s.typed("ethics quiz")
        let p2 = s.plan(g, typed)
        expect("plan cache invalidates on typed change", p0 != p2)
        let target = s.now[0]
        s.unfolded = .day(target.due!)
        s.open = target.id
        let p3 = s.plan(g, Typed(), tall: nil)
        let p4 = s.plan(g, Typed(), tall: Tall(id: target.id, left: 260))
        expect("plan cache invalidates on tall change", p3 != p4)
    }

    // 19. Ruler exact width separation (no rounding)
    do {
        let sample = "Case presentation with care plan and nursing interventions"
        let rA = Ruler.rows(sample, Grid.title, 180.1, most: 10)
        let rB = Ruler.rows(sample, Grid.title, 180.9, most: 10)
        let refA = min(max(Int((NSAttributedString(string: sample, attributes: [.font: NSFont.systemFont(ofSize: Grid.title), .kern: Ruler.tracking(Grid.title)]).boundingRect(with: NSSize(width: 180.1 - 2, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading]).height / (Grid.title * Ruler.natural)).rounded()), 1), 10)
        let refB = min(max(Int((NSAttributedString(string: sample, attributes: [.font: NSFont.systemFont(ofSize: Grid.title), .kern: Ruler.tracking(Grid.title)]).boundingRect(with: NSSize(width: 180.9 - 2, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading]).height / (Grid.title * Ruler.natural)).rounded()), 1), 10)
        expect("Ruler.rows matches uncached reference for unrounded widths", rA == refA && rB == refB)
    }

    // 20. Ruler.width matches uncached NSAttributedString
    do {
        let samples = ["Today", "Health Assessment", "Monday, January 4", "Very High priority", "Bring gloves & soap"]
        let ok = samples.allSatisfy { s in
            let w = Ruler.width(s, Grid.text)
            let ref = ceil(NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: Grid.text), .kern: Ruler.tracking(Grid.text)]).size().width)
            return w == ref
        }
        expect("Ruler.width matches uncached reference", ok)
    }

    // The filter and the blank row
    do {
        let s = freshStore(), p0 = s.plan(g, Typed()); s.sieve = Sieve(fact: .priority, name: "High"); let p1 = s.plan(g, Typed()); s.sieve = nil; s.blank = .today
        expect("plan cache invalidates on the filter and on a blank row", p0 != p1 && s.plan(g, Typed()) != p0)
    }

    // 21. Cache hit returns exact same Plan
    do {
        let s = freshStore()
        let p0 = s.plan(g, Typed())
        let p1 = s.plan(g, Typed())
        expect("plan cache returns identical plan when unchanged", p0 == p1)
    }
}
