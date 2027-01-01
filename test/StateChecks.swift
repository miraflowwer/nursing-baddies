import Foundation

private final class SlowEars: Ears {
    let sound = Sound()
    var told: (Heard) -> Void = { _ in }
    var all = Heard()
    var opens = 0, closes = 0, live = false
    var openDelay: Double = 0
    var closeDelay: Double = 0.15
    var openError: Deaf?
    func open(fetching: @escaping (Double) -> Void, told: @escaping (Heard) -> Void, lost: @escaping () -> Void) async throws {
        opens += 1
        if openDelay > 0 { try? await Task.sleep(for: .seconds(openDelay)) }
        if let openError { throw openError }
        self.told = told
        live = true
    }
    func close() async -> Heard {
        closes += 1
        if closeDelay > 0 { try? await Task.sleep(for: .seconds(closeDelay)) }
        live = false
        return all
    }
    func say(_ s: String, _ open: String = "") { all = Heard(said: words(s), saying: words(open)); told(all) }
}

func checkState() {
    let fm = FileManager.default
    let tmp = fm.temporaryDirectory.appending(path: "nb-state-\(UUID().uuidString)")
    try! fm.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: tmp) }

    func dated(_ x: String, _ subject: String, _ type: String, _ n: Int, term: Int = 12) -> Work {
        var w = Work(title: x, subject: subject); w.type = type; w.due = day(2027, 1, n); w.term = term; return w
    }
    func syncHear(_ s: Store, _ x: String, open: Bool = false) {
        let h = open ? Heard(saying: words(x)) : Heard(said: words(x))
        (s.ears as? Mouth)?.all = h
        (s.ears as? SlowEars)?.all = h
        if open {
            s.hear(h)
            _ = until { !s.tally.reading && !s.tally.unread && s.tally.taken.heard == h }
        } else {
            for sure in [0.99, 1.0] {
                let h2 = Heard(said: x.split(separator: " ").map { Word(text: String($0), sure: sure) })
                (s.ears as? Mouth)?.all = h2
                (s.ears as? SlowEars)?.all = h2
                s.hear(h2)
                _ = until { !s.tally.reading && !s.tally.unread && s.tally.taken.heard == h2 }
            }
        }
    }
    func openTalk(_ s: Store) { s.beginTalk(); _ = until { s.talk?.stage == .listening } }
    func shutTalk(_ s: Store) { s.endTalk(); _ = until { s.talk == nil } }
    func fresh(_ items: [Work]) -> Store { let s = Store(today: t); s.items = items; s.ears = Mouth(); return s }

    let exam = dated("Exam", "Ethics", "Exam", 15)
    let pcom = dated("Quiz", "Purposive Communication", "Test", 8)
    let funda = dated("Quiz", "Fundamentals of Nursing", "Test", 10)

    // 1. Interleaved manual and spoken undo order
    do {
        let s = fresh([exam, pcom, funda])
        openTalk(s)
        syncHear(s, "Move the Ethics exam to January 20.")
        expect("1a: spoken move waits", s.batch.first { $0.id == exam.id }?.due == day(2027, 1, 20))
        s.edit(pcom.id) { $0.priority = "High" }
        expect("1a: manual edit changed pcom", s.items.first { $0.id == pcom.id }?.priority == "High")
        syncHear(s, "Move the Ethics exam to January 20. Delete the Funda quiz.")
        expect("1a: second spoken order waits", s.erased.contains(funda.id))
        s.edit(pcom.id) { $0.note = "bring pen" }
        expect("1a: second manual edit changed pcom note", s.items.first { $0.id == pcom.id }?.note == "bring pen")

        s.undo()
        expect("1a: undo 1 reverts manual note only", s.items.first { $0.id == pcom.id }?.note == "" && s.items.first { $0.id == pcom.id }?.priority == "High" && s.erased.contains(funda.id))
        s.undo()
        expect("1a: undo 2 reverts spoken delete only", !s.erased.contains(funda.id) && s.batch.first { $0.id == exam.id }?.due == day(2027, 1, 20) && s.items.first { $0.id == pcom.id }?.priority == "High")
        s.undo()
        expect("1a: undo 3 reverts manual priority only", s.items.first { $0.id == pcom.id }?.priority == "Medium" && s.batch.first { $0.id == exam.id }?.due == day(2027, 1, 20))
        s.undo()
        expect("1a: undo 4 reverts spoken move", s.batch.isEmpty && s.items == [exam, pcom, funda])
        syncHear(s, "Move the Ethics exam to January 20. Delete the Funda quiz.")
        expect("1a: re-read after undo does not revive orders", s.batch.isEmpty && s.erased.isEmpty)
        shutTalk(s)
    }

    // 1b. Calling undoSaid() directly while talking must not push an extra entry onto `said`
    do {
        let s = fresh([exam, pcom])
        openTalk(s)
        syncHear(s, "Move the Ethics exam to January 20.")
        s.edit(pcom.id) { $0.priority = "High" }
        _ = s.undoSaid()
        expect("1b: undoSaid undid spoken move", !s.batch.contains { $0.id == exam.id } && s.items.first { $0.id == pcom.id }?.priority == "High")
        s.undo()
        expect("1b: next Cmd-Z undoes manual edit instead of trying another spoken undo", s.items.first { $0.id == pcom.id }?.priority == "Medium" && s.batch.isEmpty)
        shutTalk(s)
    }

    // 1c. Two consecutive spoken orders interleaved with a manual edit, then revised transcript after undo
    do {
        let s = fresh([exam, pcom, funda])
        openTalk(s)
        syncHear(s, "Move the Ethics exam to January 20.")
        syncHear(s, "Move the Ethics exam to January 20. Move the Pcom quiz to January 18.")
        s.edit(funda.id) { $0.priority = "High" }
        s.undo()
        expect("1c: undo 1 reverts manual edit", s.items.first { $0.id == funda.id }?.priority == "Medium" && s.batch.first { $0.id == pcom.id }?.due == day(2027, 1, 18))
        s.undo()
        expect("1c: undo 2 reverts Pcom move", s.batch.first { $0.id == pcom.id } == nil && s.batch.first { $0.id == exam.id }?.due == day(2027, 1, 20))
        syncHear(s, "Move the Ethics exam to January 20. Move the Pcom quiz to January 18. Pathfit quiz on January 22.")
        expect("1c: revised transcript keeps Pcom undone and adds Pathfit", s.batch.first { $0.id == pcom.id } == nil && s.batch.contains { $0.subject == "Pathfit" })
        shutTalk(s)
    }

    // 1d. Spoken order undone after talk ends, with manual edit before and after
    do {
        let s = fresh([exam, pcom])
        s.edit(pcom.id) { $0.priority = "High" }
        openTalk(s)
        syncHear(s, "Move the Ethics exam to January 20.")
        shutTalk(s)
        s.edit(pcom.id) { $0.note = "check" }
        s.undo()
        expect("1d: undo 1 reverts post-talk manual edit", s.items.first { $0.id == pcom.id }?.note == "" && s.batch.first { $0.id == exam.id }?.due == day(2027, 1, 20))
        s.undo()
        expect("1d: undo 2 reverts spoken move from ended talk", s.batch.isEmpty && s.items.first { $0.id == pcom.id }?.priority == "High")
        s.undo()
        expect("1d: undo 3 reverts pre-talk manual edit", s.items.first { $0.id == pcom.id }?.priority == "Medium")
    }

    // 1e. Undo order when deleting two items sequentially
    do {
        let s = fresh([exam, pcom])
        openTalk(s)
        syncHear(s, "Delete the Ethics exam.")
        let before = s.understoodLast
        syncHear(s, "Delete the Ethics exam. Delete the Pcom quiz.")
        expect("1e: both erased", s.erased == [exam.id, pcom.id] && s.understoodLast != before)
        s.undo()
        expect("1e: undo 1 brings back pcom only", s.erased == [exam.id])
        s.edit(pcom.id) { $0.priority = "High" }
        s.undo()
        expect("1e: undo 2 reverts manual edit before exam", s.items.first { $0.id == pcom.id }?.priority == "Medium" && s.erased == [exam.id])
        s.undo()
        expect("1e: undo 3 brings back exam", s.erased.isEmpty && s.batch.isEmpty)
        shutTalk(s)
    }

    // 1f. Restore with slow close() followed by immediate beginTalk() in .listening, .opening, .ending
    do {
        let backup = Backup(saved: t, items: [exam], terms: Term.standard, lead: Store.standardLead)

        // Case 1: restore during .listening
        let s1 = Store(today: t); let e1 = SlowEars(); e1.closeDelay = 0.2; s1.ears = e1; s1.items = [exam]
        s1.beginTalk(); _ = until { s1.talk?.stage == .listening }
        try! s1.restore(backup)
        s1.beginTalk()
        expect("1f-listening: new talk waits for close then opens and stays live (opens=\(e1.opens), closes=\(e1.closes), live=\(e1.live))",
               until(2) { s1.talk?.stage == .listening } && e1.opens == 2 && e1.closes == 1 && e1.live)
        RunLoop.main.run(until: .now + 0.3)
        expect("1f-listening: old close did not shut new talk (closes=\(e1.closes), live=\(e1.live))", e1.closes == 1 && e1.live && s1.talk?.stage == .listening)
        shutTalk(s1)
        expect("1f-listening: final close count is 2", e1.closes == 2 && !e1.live)

        // Case 2: restore while still .opening
        let s2 = Store(today: t); let e2 = SlowEars(); e2.openDelay = 0.2; e2.closeDelay = 0.15; s2.ears = e2; s2.items = [exam]
        s2.beginTalk(); _ = until { e2.opens == 1 }
        expect("1f-opening: still opening before restore", s2.talk?.stage == .opening)
        try! s2.restore(backup)
        s2.beginTalk()
        expect("1f-opening: new talk waits for first open+close then opens (opens=\(e2.opens), closes=\(e2.closes), live=\(e2.live))",
               until(3) { s2.talk?.stage == .listening } && e2.opens == 2 && e2.closes == 1 && e2.live)
        RunLoop.main.run(until: .now + 0.3)
        expect("1f-opening: old close did not shut new talk (closes=\(e2.closes), live=\(e2.live))", e2.closes == 1 && e2.live && s2.talk?.stage == .listening)
        shutTalk(s2)
        expect("1f-opening: final close count is 2", e2.closes == 2 && !e2.live)

        // Case 3: restore while .ending
        let s3 = Store(today: t); let e3 = SlowEars(); e3.closeDelay = 0.25; s3.ears = e3; s3.items = [exam]
        s3.beginTalk(); _ = until { s3.talk?.stage == .listening }
        s3.endTalk()
        expect("1f-ending: is ending before restore", s3.talk?.stage == .ending)
        try! s3.restore(backup)
        s3.beginTalk()
        expect("1f-ending: new talk waits for ending close then opens (opens=\(e3.opens), closes=\(e3.closes), live=\(e3.live))",
               until(3) { s3.talk?.stage == .listening } && e3.opens == 2 && e3.closes == 1 && e3.live)
        RunLoop.main.run(until: .now + 0.35)
        expect("1f-ending: old close did not shut new talk (closes=\(e3.closes), live=\(e3.live))", e3.closes == 1 && e3.live && s3.talk?.stage == .listening)
        shutTalk(s3)
        expect("1f-ending: final close count is 2", e3.closes == 2 && !e3.live)
    }

    // 2a. Subject A renamed to B, then new subject named A added
    do {
        let s = fresh([])
        _ = s.addSubject("Alpha", to: 12)
        openTalk(s)
        syncHear(s, "Alpha quiz on January 12.")
        expect("2a: alpha quiz heard", s.batch.count == 1 && s.batch[0].subject == "Alpha")
        let err1 = s.rename("Alpha", in: 12, to: "Beta")
        let err2 = s.addSubject("Alpha", to: 12)
        expect("2a: rename and reuse succeeded", err1 == nil && err2 == nil)
        expect("2a: existing batch item moved to Beta", s.batch.first?.subject == "Beta")
        syncHear(s, "Alpha quiz on January 12. Alpha exam on January 13.")
        let examItem = s.batch.first { $0.type == "Exam" }
        let quizItem = s.batch.first { $0.type == "Test" }
        expect("2a: new speech 'Alpha exam' routes to new Alpha, existing quiz stays with Beta (got quiz=\(quizItem?.subject ?? "-"), exam=\(examItem?.subject ?? "-"))",
               quizItem?.subject == "Beta" && examItem?.subject == "Alpha")
        shutTalk(s)
    }

    // 2b. Rename in an older semester (11) while newest (12) has the same name
    do {
        let bio11 = dated("Quiz", "Pathfit", "Test", 10, term: 11)
        let bio12 = dated("Exam", "Pathfit", "Exam", 12, term: 12)
        let s = fresh([bio11, bio12])
        _ = s.addSubject("Pathfit", to: 11)
        _ = s.rename("Pathfit", in: 11, to: "PE 1")
        expect("2b: only term 11 item moved to PE 1", s.items.first { $0.id == bio11.id }?.subject == "PE 1" && s.items.first { $0.id == bio12.id }?.subject == "Pathfit")
        openTalk(s)
        syncHear(s, "Pathfit quiz on January 20.")
        expect("2b: new speech 'Pathfit' routes to term 12 Pathfit", s.batch.count == 1 && s.batch[0].term == 12 && s.batch[0].subject == "Pathfit")
        shutTalk(s)
    }

    // 2c. Swapped names: A -> Temp, B -> A, Temp -> B
    do {
        let s = fresh([])
        _ = s.addSubject("Alpha", to: 12)
        _ = s.addSubject("Beta", to: 12)
        let aItem = dated("Alpha Work", "Alpha", "Test", 10, term: 12)
        let bItem = dated("Beta Work", "Beta", "Test", 11, term: 12)
        s.items = [aItem, bItem]
        openTalk(s)
        expect("2c: swap step 1", s.rename("Alpha", in: 12, to: "Temp") == nil)
        expect("2c: swap step 2", s.rename("Beta", in: 12, to: "Alpha") == nil)
        expect("2c: swap step 3", s.rename("Temp", in: 12, to: "Beta") == nil)
        expect("2c: existing items swapped subjects", s.items.first { $0.id == aItem.id }?.subject == "Beta" && s.items.first { $0.id == bItem.id }?.subject == "Alpha")
        syncHear(s, "Alpha quiz on January 20. Beta exam on January 21.")
        let q = s.batch.first { $0.type == "Test" }
        let e = s.batch.first { $0.type == "Exam" }
        expect("2c: after swap, new speech routes to subjects that carry those names now (got q=\(q?.subject ?? "-"), e=\(e?.subject ?? "-"))",
               q?.subject == "Alpha" && e?.subject == "Beta")
        shutTalk(s)
    }

    // 2d. Rename undone during a recording
    do {
        let s = fresh([dated("Quiz", "Pathfit", "Test", 12)])
        openTalk(s)
        syncHear(s, "Pathfit exam on January 18.")
        _ = s.rename("Pathfit", in: 12, to: "Wellness")
        expect("2d: renamed to Wellness", s.batch.first?.subject == "Wellness" && s.items.first?.subject == "Wellness")
        s.undo()
        expect("2d: undone back to Pathfit", s.batch.first?.subject == "Pathfit" && s.items.first?.subject == "Pathfit")
        syncHear(s, "Pathfit exam on January 18. Pathfit report on January 19.")
        expect("2d: subsequent speech routes to Pathfit with no duplicates", s.batch.count == 2 && s.batch.allSatisfy { $0.subject == "Pathfit" })
        shutTalk(s)
    }

    // 2e. Reused name through hear(), exact revision, undoSaid(), endTalk(), and a second recording
    do {
        let s = fresh([exam])
        _ = s.addSubject("Alpha", to: 12)
        openTalk(s)
        syncHear(s, "Alpha quiz on January 12.")
        let quizID = s.batch.first!.id
        _ = s.rename("Alpha", in: 12, to: "Beta")
        _ = s.addSubject("Alpha", to: 12)
        // Exact recognizer revises the earlier sentence (changes date & time) AND adds new speech after rename
        syncHear(s, "Alpha quiz on January 14 at 8 am. Alpha exam on January 13. Move the Ethics exam to January 20.")
        expect("2e-revise: quiz stays Beta, new exam is Alpha (batch=\(s.batch.map { "\($0.subject):\($0.type)" }))",
               s.batch.first { $0.id == quizID }?.subject == "Beta" &&
               s.batch.first { $0.type == "Exam" && $0.id != exam.id }?.subject == "Alpha")
        // Undo the spoken move of Ethics exam via undoSaid()
        expect("2e-undoSaid: undid move order", s.undoSaid() && !s.batch.contains { $0.id == exam.id })
        expect("2e-undoSaid: quiz still Beta, exam still Alpha (batch=\(s.batch.map { "\($0.subject):\($0.type)" }))",
               s.batch.first { $0.id == quizID }?.subject == "Beta" &&
               s.batch.first { $0.type == "Exam" && $0.id != exam.id }?.subject == "Alpha")
        shutTalk(s)
        expect("2e-endTalk: quiz still Beta, exam still Alpha (batch=\(s.batch.map { "\($0.subject):\($0.type)" }))",
               s.batch.first { $0.id == quizID }?.subject == "Beta" &&
               s.batch.first { $0.type == "Exam" && $0.id != exam.id }?.subject == "Alpha")
        // Second recording: "Alpha report" goes to new Alpha, existing Beta quiz stays Beta
        openTalk(s)
        syncHear(s, "Alpha report on January 16.")
        shutTalk(s)
        expect("2e-secondTalk: quiz stays Beta, report is Alpha (batch=\(s.batch.map { "\($0.subject):\($0.type)" }))",
               s.batch.first { $0.id == quizID }?.subject == "Beta" &&
               s.batch.first { $0.type == "Reporting" }?.subject == "Alpha")
    }

    // 2f. Swapped names through hear(), undoSaid(), endTalk(), and a second recording
    do {
        let s = fresh([exam])
        _ = s.addSubject("Alpha", to: 12)
        _ = s.addSubject("Beta", to: 12)
        openTalk(s)
        syncHear(s, "Alpha quiz on January 12. Beta report on January 13.")
        let alphaQuizID = s.batch.first { $0.subject == "Alpha" }!.id
        let betaReportID = s.batch.first { $0.subject == "Beta" }!.id
        _ = s.rename("Alpha", in: 12, to: "Temp")
        _ = s.rename("Beta", in: 12, to: "Alpha")
        _ = s.rename("Temp", in: 12, to: "Beta")
        expect("2f-afterSwap: prior items swapped",
               s.batch.first { $0.id == alphaQuizID }?.subject == "Beta" &&
               s.batch.first { $0.id == betaReportID }?.subject == "Alpha")
        syncHear(s, "Alpha quiz on January 12. Beta report on January 13. Alpha exam on January 14. Move the Ethics exam to January 20.")
        expect("2f-hear: new Alpha exam goes to new Alpha, prior items keep swapped subjects (batch=\(s.batch.map { "\($0.subject):\($0.type)" }))",
               s.batch.first { $0.id == alphaQuizID }?.subject == "Beta" &&
               s.batch.first { $0.id == betaReportID }?.subject == "Alpha" &&
               s.batch.first { $0.type == "Exam" && $0.id != exam.id }?.subject == "Alpha")
        _ = s.undoSaid()
        shutTalk(s)
        expect("2f-endTalk: still intact after undoSaid + endTalk",
               s.batch.first { $0.id == alphaQuizID }?.subject == "Beta" &&
               s.batch.first { $0.id == betaReportID }?.subject == "Alpha" &&
               s.batch.first { $0.type == "Exam" && $0.id != exam.id }?.subject == "Alpha")
        openTalk(s)
        syncHear(s, "Beta activity on January 17.")
        shutTalk(s)
        expect("2f-secondTalk: Beta activity goes to Beta",
               s.batch.first { $0.id == alphaQuizID }?.subject == "Beta" &&
               s.batch.first { $0.id == betaReportID }?.subject == "Alpha" &&
               s.batch.first { $0.type == "Activity" }?.subject == "Beta")
    }

    // 3a. Restore while speaking: talk ends and pre-restore orders never apply to restored data
    do {
        let backupItem = dated("Backup Exam", "Ethics", "Exam", 22)
        let backup = Backup(saved: t, items: [backupItem], terms: Term.standard, lead: Store.standardLead)
        let s = fresh([exam, pcom])
        openTalk(s)
        syncHear(s, "Delete the Ethics exam. Move the Pcom quiz to January 19.")
        expect("3a: pre-restore talk active", s.talk != nil && s.batch.count == 2)
        try! s.restore(backup)
        expect("3a: restore ended talk and cleared pre-restore orders", s.talk == nil && s.items == [backupItem] && s.batch.isEmpty && s.erased.isEmpty)
        RunLoop.main.run(until: .now + 0.2)
        expect("3a: after wait, restored data untouched", s.items == [backupItem] && s.batch.isEmpty && s.erased.isEmpty)
        s.undo()
        expect("3a: undo restore brings back items, batch and erased", s.items == [exam, pcom] && s.batch.count == 2 && s.erased.contains(exam.id))
    }

    // 3b. Restore while a batch waits (with backup having its own waiting batch)
    do {
        let backupItem = dated("Backup Exam", "Ethics", "Exam", 22)
        let backupWait = dated("Backup Wait", "Ethics", "Test", 23)
        let backup = Backup(saved: t, items: [backupItem], terms: Term.standard, lead: Store.standardLead, waiting: [backupWait])
        let s = fresh([exam])
        s.batch = [pcom]
        try! s.restore(backup)
        expect("3b: restore replaced items and waiting batch", s.items == [backupItem] && s.batch == [backupWait] && s.erased.isEmpty)
        s.undo()
        expect("3b: undo restore brings back prior items and waiting batch", s.items == [exam] && s.batch == [pcom])
    }

    // 3c. Reset (Start Again From Your Sheet) while speaking or while batch waits
    do {
        let s = fresh([exam, pcom])
        openTalk(s)
        syncHear(s, "Delete the Ethics exam. Pathfit quiz on January 18.")
        s.reset()
        expect("3c: reset ended talk and cleared batch/erased", s.talk == nil && s.batch.isEmpty && s.erased.isEmpty)
        RunLoop.main.run(until: .now + 0.2)
        expect("3c: after wait, reset data untouched", s.batch.isEmpty && s.erased.isEmpty)
        s.undo()
        expect("3c: undo reset restores items, batch and erased", s.items == [exam, pcom] && s.batch.count == 2 && s.erased.contains(exam.id))
    }

    // 4. Deleting a semester while speech or batch refers to it
    do {
        let s = fresh([])
        _ = s.begin(21, ["Pharmacology"])
        let pharma = dated("Quiz", "Pharmacology", "Test", 15, term: 21)
        s.batch = [pharma]
        s.end(21)
        expect("4a: semester with waiting batch item cannot be deleted", s.terms.contains { $0.id == 21 })
        s.batch = []
        openTalk(s)
        syncHear(s, "Pharmacology quiz on January 15.", open: true)
        s.end(21)
        expect("4b: empty semester removed when batch empty", !s.terms.contains { $0.id == 21 })
        shutTalk(s)
        expect("4b: after talk ends, no batch item belongs to deleted semester 21", s.batch.allSatisfy { $0.term != 21 })
    }

    // 5. Saving & Backup integrity checks (temp folder only)
    do {
        let f1 = tmp.appending(path: "flush/Work.json")
        let s1 = Store(file: f1); s1.gathers = true
        let q = dated("Flush test", "Ethics", "Test", 9)
        s1.items = [q]
        expect("5a: debounced write not yet on disk", !fm.fileExists(atPath: f1.path))
        s1.flush()
        expect("5a: flush within pause writes latest state", fm.fileExists(atPath: f1.path) && Store(file: f1).items == [q])

        let f2 = tmp.appending(path: "newer/Work.json")
        try! fm.createDirectory(at: f2.deletingLastPathComponent(), withIntermediateDirectories: true)
        let newerRaw = "{\"format\":99,\"items\":[]}"
        try! newerRaw.write(to: f2, atomically: true, encoding: .utf8)
        let s2 = Store(file: f2)
        s2.items = [q]
        s2.flush()
        let onDisk = try? String(contentsOf: f2, encoding: .utf8)
        let filesInDir = (try? fm.contentsOfDirectory(atPath: f2.deletingLastPathComponent().path)) ?? []
        expect("5b: newer Work.json is NOT overwritten or moved and problem is shown",
               s2.problem?.lowercased().contains("newer") == true &&
               onDisk == newerRaw &&
               filesInDir == ["Work.json"])

        let f3 = tmp.appending(path: "damaged2/Work.json")
        try! fm.createDirectory(at: f3.deletingLastPathComponent(), withIntermediateDirectories: true)
        try! "{bad1".write(to: f3, atomically: true, encoding: .utf8)
        let d1 = Store(file: f3)
        expect("5c: first damaged moved", d1.problem != nil && d1.file == f3)
        try! "{bad2".write(to: f3, atomically: true, encoding: .utf8)
        let d2 = Store(file: f3)
        let asideCount = ((try? fm.contentsOfDirectory(atPath: f3.deletingLastPathComponent().path)) ?? []).filter { $0.hasPrefix("Unreadable") }.count
        expect("5c: second damaged same second also moved cleanly (count=\(asideCount), file=\(d2.file != nil))",
               d2.problem != nil && d2.file == f3 && asideCount == 2)

        // 5d. Waiting drafts are repaired (duplicate exact copy dropped, different copy gets new id, invalid term moves to newest), while items stay strict
        let dupID = UUID().uuidString
        let dupExact = tmp.appending(path: "dupExact.json")
        try! "{\"format\":4,\"items\":[{\"title\":\"Keep\",\"term\":12}],\"waiting\":[{\"id\":\"\(dupID)\",\"title\":\"A\",\"term\":12},{\"id\":\"\(dupID)\",\"title\":\"A\",\"term\":12}]}".write(to: dupExact, atomically: true, encoding: .utf8)
        let dupDiff = tmp.appending(path: "dupDiff.json")
        try! "{\"format\":4,\"items\":[{\"title\":\"Keep\",\"term\":12}],\"waiting\":[{\"id\":\"\(dupID)\",\"title\":\"A\",\"term\":12},{\"id\":\"\(dupID)\",\"title\":\"B\",\"term\":12}]}".write(to: dupDiff, atomically: true, encoding: .utf8)
        let badWaitTerm = tmp.appending(path: "badWaitTerm.json")
        try! "{\"format\":4,\"items\":[{\"title\":\"Keep\",\"term\":12}],\"waiting\":[{\"title\":\"A\",\"term\":99}]}".write(to: badWaitTerm, atomically: true, encoding: .utf8)
        let badItemTerm = tmp.appending(path: "badItemTerm.json")
        try! "{\"format\":4,\"items\":[{\"title\":\"Bad\",\"term\":99}]}".write(to: badItemTerm, atomically: true, encoding: .utf8)
        let dupItem = tmp.appending(path: "dupItem.json")
        try! "{\"format\":4,\"items\":[{\"id\":\"\(dupID)\",\"title\":\"A\",\"term\":12},{\"id\":\"\(dupID)\",\"title\":\"B\",\"term\":12}]}".write(to: dupItem, atomically: true, encoding: .utf8)

        let bExact = try? Backup.read(dupExact)
        expect("5d: exact duplicate waiting draft dropped", bExact?.items.count == 1 && bExact?.waiting?.count == 1)
        let bDiff = try? Backup.read(dupDiff)
        expect("5d: non-identical duplicate waiting draft given new id", bDiff?.waiting?.count == 2 && Set(bDiff!.waiting!.map(\.id)).count == 2)
        let bBadWait = try? Backup.read(badWaitTerm)
        expect("5d: invalid waiting term repaired to newest valid term", bBadWait?.waiting?.count == 1 && bBadWait?.waiting?[0].term == bBadWait?.fullTerms.last?.id)
        expect("5d: invalid item term still refused", (try? Backup.read(badItemTerm)) == nil)
        expect("5d: duplicate item id still refused", (try? Backup.read(dupItem)) == nil)
    }

    // 6. Seeded randomized fuzzer through hear() and endTalk() with fake ears (3 seeds, >= 300 sequences)
    struct RNG {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
        mutating func int(_ n: Int) -> Int { Int(next() % UInt64(n)) }
    }

    func checkInvariants(_ s: Store, _ ctx: String) -> String? {
        if Set(s.items.map(\.id)).count != s.items.count { return "\(ctx): duplicate id in items" }
        if Set(s.batch.map(\.id)).count != s.batch.count { return "\(ctx): duplicate id in batch" }
        if !s.items.allSatisfy({ Term.valid($0.term) }) { return "\(ctx): invalid term in items" }
        if !s.batch.allSatisfy({ Term.valid($0.term) }) { return "\(ctx): invalid term in batch" }
        let shelves = s.shelves
        for w in s.items + s.batch {
            guard let tm = shelves.first(where: { $0.id == w.term }) else { return "\(ctx): missing term \(w.term)" }
            if !w.subject.isEmpty && !tm.subjects.contains(where: { $0.name == w.subject }) {
                return "\(ctx): missing subject \(w.subject) in term \(w.term)"
            }
        }
        return nil
    }

    let seeds: [UInt64] = [0x5EED1234CAFEBABE, 0x123456789ABCDEF0, 0xA1B2C3D4E5F60718]
    var fuzzFailure: String?
    let subjects = ["Ethics", "Pathfit", "Micropara"]
    let backupSnap = Backup(saved: t, items: [exam], terms: Term.standard, lead: Store.standardLead)
    let phrases = [
        "Ethics quiz on January 18.",
        "Pathfit report on January 19.",
        "Move the Ethics exam to January 20.",
        "Delete the Ethics exam.",
    ]

    outer: for seed in seeds {
        var rng = RNG(state: seed)
        for seq in 0..<110 {
            let s = fresh([exam, pcom])
            var ops: [String] = []
            let steps = 4 + rng.int(5)
            var transcript = ""
            var expectedItems = Set(s.items.map(\.id))
            var expectedBatch = Set(s.batch.map(\.id))
            let startItems = s.items, startBatch = s.batch, startErased = s.erased, startTerms = s.terms, startLead = s.lead
            var undoable = true
            var usedTalk = false

            for step in 0..<steps {
                let op = rng.int(13)
                switch op {
                case 0: // growing partial via hear()
                    if s.talk == nil { openTalk(s) }
                    let add = phrases[rng.int(phrases.count)]
                    transcript = transcript.isEmpty ? add : transcript + " " + add
                    syncHear(s, transcript, open: true)
                    expectedBatch = Set(s.batch.map(\.id))
                    undoable = false; usedTalk = true
                    ops.append("hearPartial(\(add))")
                case 1: // revised transcript via hear()
                    if s.talk == nil { openTalk(s) }
                    let add = phrases[rng.int(phrases.count)]
                    transcript = add
                    syncHear(s, transcript, open: false)
                    expectedBatch = Set(s.batch.map(\.id))
                    undoable = false; usedTalk = true
                    ops.append("hearRevise(\(add))")
                case 2: // endTalk()
                    if s.talk != nil {
                        shutTalk(s)
                        transcript = ""
                        expectedBatch = Set(s.batch.map(\.id))
                        undoable = false
                        ops.append("endTalk")
                    }
                case 3: // edit a random item (including batch)
                    let pool = s.items + s.batch
                    if !pool.isEmpty {
                        let w = pool[rng.int(pool.count)]
                        let p = priorities[rng.int(priorities.count)]
                        let beforeI = Set(s.items.map(\.id)), beforeB = Set(s.batch.map(\.id))
                        s.edit(w.id) { $0.priority = p }
                        if Set(s.items.map(\.id)) != beforeI || Set(s.batch.map(\.id)) != beforeB {
                            fuzzFailure = "seed=\(seed) seq=\(seq) step=\(step) ops=\(ops): edit changed ids"
                            break outer
                        }
                        expectedItems = beforeI; expectedBatch = beforeB
                        ops.append("edit(\(w.title),\(p))")
                    }
                case 4: // tick a random item (including batch)
                    let pool = s.items + s.batch
                    if !pool.isEmpty {
                        let w = pool[rng.int(pool.count)]
                        let beforeI = Set(s.items.map(\.id)), beforeB = Set(s.batch.map(\.id))
                        s.tick(w)
                        if Set(s.items.map(\.id)) != beforeI || Set(s.batch.map(\.id)) != beforeB {
                            fuzzFailure = "seed=\(seed) seq=\(seq) step=\(step) ops=\(ops): tick changed ids"
                            break outer
                        }
                        expectedItems = beforeI; expectedBatch = beforeB
                        ops.append("tick(\(w.title))")
                    }
                case 5: // delete a random item (items or batch)
                    let pool = s.items + s.batch
                    if !pool.isEmpty {
                        let w = pool[rng.int(pool.count)]
                        let wasErased = s.erased.contains(w.id)
                        let wasInBatch = s.batch.contains { $0.id == w.id }
                        let wasInItems = s.items.contains { $0.id == w.id }
                        s.remove(w)
                        if wasInBatch && !wasErased {
                            expectedBatch.remove(w.id)
                        } else if !wasInBatch && wasInItems {
                            expectedItems.remove(w.id)
                        }
                        if Set(s.items.map(\.id)) != expectedItems || Set(s.batch.map(\.id)) != expectedBatch {
                            fuzzFailure = "seed=\(seed) seq=\(seq) step=\(step) ops=\(ops): delete id mismatch"
                            break outer
                        }
                        ops.append("delete(\(w.title))")
                    }
                case 6: // rename a random subject
                    let from = subjects[rng.int(subjects.count)]
                    let to = subjects[rng.int(subjects.count)] + "\(rng.int(3))"
                    let beforeI = Set(s.items.map(\.id)), beforeB = Set(s.batch.map(\.id))
                    _ = s.rename(from, in: 12, to: to)
                    if Set(s.items.map(\.id)) != beforeI || Set(s.batch.map(\.id)) != beforeB {
                        fuzzFailure = "seed=\(seed) seq=\(seq) step=\(step) ops=\(ops): rename changed ids"
                        break outer
                    }
                    expectedItems = beforeI; expectedBatch = beforeB
                    ops.append("rename(\(from)->\(to))")
                case 7: // remove empty semester
                    if s.terms.contains(where: { $0.id == 21 }) {
                        s.end(21)
                        ops.append("endTerm(21)")
                    } else {
                        _ = s.begin(21, ["Pharmacology"])
                        ops.append("beginTerm(21)")
                    }
                case 8: // undo by hand
                    s.undo()
                    expectedItems = Set(s.items.map(\.id))
                    expectedBatch = Set(s.batch.map(\.id))
                    ops.append("undo")
                case 9: // undo by voice
                    _ = s.undoSaid()
                    expectedItems = Set(s.items.map(\.id))
                    expectedBatch = Set(s.batch.map(\.id))
                    ops.append("undoSaid")
                case 10: // addAll
                    let keep = Set(s.batch.map(\.id)).subtracting(s.erased)
                    let drop = Set(s.batch.map(\.id)).intersection(s.erased)
                    s.addAll()
                    expectedItems = expectedItems.union(keep).subtracting(drop)
                    expectedBatch = []
                    if Set(s.items.map(\.id)) != expectedItems || Set(s.batch.map(\.id)) != expectedBatch {
                        fuzzFailure = "seed=\(seed) seq=\(seq) step=\(step) ops=\(ops): addAll id mismatch"
                        break outer
                    }
                    ops.append("addAll")
                case 11: // leaveAllOut
                    s.leaveAllOut()
                    expectedBatch = []
                    if Set(s.batch.map(\.id)) != expectedBatch {
                        fuzzFailure = "seed=\(seed) seq=\(seq) step=\(step) ops=\(ops): leaveAllOut id mismatch"
                        break outer
                    }
                    ops.append("leaveAllOut")
                default: // restore mid-speech or with waiting batch
                    try? s.restore(backupSnap)
                    transcript = ""
                    expectedItems = Set(backupSnap.items.map(\.id))
                    expectedBatch = Set((backupSnap.waiting ?? []).map(\.id))
                    if Set(s.items.map(\.id)) != expectedItems || Set(s.batch.map(\.id)) != expectedBatch {
                        fuzzFailure = "seed=\(seed) seq=\(seq) step=\(step) ops=\(ops): restore id mismatch"
                        break outer
                    }
                    ops.append("restore")
                }
                if let err = checkInvariants(s, "seed=\(seed) seq=\(seq) step=\(step) ops=\(ops)") {
                    fuzzFailure = err
                    break outer
                }
            }
            if s.talk != nil { shutTalk(s) }
            // Exact-start undo invariant for sequences without non-undoable speech transcript operations
            if undoable && !usedTalk {
                for _ in 0..<(steps + 5) {
                    s.undo()
                    if s.items == startItems && s.batch == startBatch && s.erased == startErased && s.terms == startTerms && s.lead == startLead { break }
                }
                if s.items != startItems || s.batch != startBatch || s.erased != startErased || s.terms != startTerms || s.lead != startLead {
                    fuzzFailure = "seed=\(seed) seq=\(seq) ops=\(ops): undo did not return to exact start"
                    break outer
                }
            }
        }
    }
    expect("6: 330 randomized sequences across 3 seeds pass invariants and id model" + (fuzzFailure.map { "\n  " + $0 } ?? ""), fuzzFailure == nil)

    // 7. Interleaved spoken orders, hand edits, leaveOut, and undo-to-start (exact planner signature + no vanished spoken deadlines)
    do {
        // Named case 7a: undo of an earlier order must keep a new deadline spoken after it
        do {
            let s = fresh([exam, pcom, funda])
            openTalk(s)
            syncHear(s, "Move the Pcom quiz to January 18.")
            syncHear(s, "Move the Pcom quiz to January 18. Pathfit report on January 19.")
            s.undo()
            expect("7a: undo of earlier order keeps Pathfit report spoken after it",
                   !s.batch.contains { $0.id == pcom.id } && s.batch.contains { $0.subject == "Pathfit" })
            shutTalk(s)
        }
        // Named case 7b: repeated delete with intervening new deadline
        do {
            let s = fresh([exam, pcom, funda])
            openTalk(s)
            syncHear(s, "Delete the Funda quiz.")
            syncHear(s, "Delete the Funda quiz. Pathfit report on January 19.")
            syncHear(s, "Delete the Funda quiz. Pathfit report on January 19. Delete the Funda quiz.")
            s.undo()
            shutTalk(s)
            for _ in 0..<10 { s.undo() }
            expect("7b: repeated delete with intervening deadline clears Funda and keeps Pathfit",
                   !s.erased.contains(funda.id) && !s.batch.contains { $0.id == funda.id } && s.batch.contains { $0.subject == "Pathfit" })
        }
        // Named case 7c: repeated delete, undo, delete again, move Pcom, undo until done
        do {
            let s = fresh([exam, pcom, funda])
            openTalk(s)
            syncHear(s, "Delete the Funda quiz.")
            syncHear(s, "Delete the Funda quiz. Delete the Funda quiz.")
            s.undo()
            syncHear(s, "Delete the Funda quiz. Delete the Funda quiz. Delete the Funda quiz.")
            syncHear(s, "Delete the Funda quiz. Delete the Funda quiz. Delete the Funda quiz. Move the Pcom quiz to January 18.")
            for _ in 0..<10 { s.undo() }
            expect("7c: repeated delete then undo then delete then move returns to start",
                   s.erased.isEmpty && s.batch.isEmpty && s.items == [exam, pcom, funda])
            shutTalk(s)
        }

        struct R { var s: UInt64; mutating func n(_ k: Int) -> Int { s = s &* 6364136223846793005 &+ 1442695040888963407; return Int((s >> 33) % UInt64(k)) } }
        let aExam = dated("Exam", "Ethics", "Exam", 15), aPcom = dated("Quiz", "Purposive Communication", "Test", 12), aFunda = dated("Quiz", "Fundamentals of Nursing", "Test", 11)
        let aLines = ["Move the Ethics exam to January 20.", "Delete the Funda quiz.", "Pathfit report on January 19.", "Micropara quiz on January 22.", "Move the Pcom quiz to January 18.", "Undo that.", "Change the Ethics exam to January 23."]
        func line(_ w: Work) -> String { "\(w.title)/\(w.subject.prefix(5))/\(w.due?.says("MMdd") ?? "-")/\(w.priority)" }
        func sig(_ s: Store) -> String {
            s.items.map(line).joined(separator: ";") + " || " +
            s.batch.filter { b in s.items.contains { $0.id == b.id } }.map(line).joined(separator: ";") + " || " +
            s.erased.map { i in s.items.first { $0.id == i }.map(line) ?? "?" }.sorted().joined()
        }
        var auditFail: String?
        let seqCount = 80
        for seq in 0..<seqCount {
            var r = R(s: UInt64(seq) &* 7919 &+ 13)
            let s = fresh([aExam, aPcom, aFunda]); let start = sig(s); openTalk(s)
            var text = "", log: [String] = []
            var prevSig = start, checkOneStep = false, usedLeaveOut = false
            for _ in 0..<(2 + r.n(5)) {
                prevSig = sig(s); checkOneStep = false
                switch r.n(6) {
                case 0:
                    let all = s.items + s.batch.filter { b in !s.items.contains { $0.id == b.id } }
                    let w = all[r.n(all.count)]
                    s.edit(w.id) { $0.priority = ["High", "Low", "Very High"][r.n(3)] }
                    log.append("edit \(w.subject)")
                    checkOneStep = true
                case 1:
                    if !s.batch.isEmpty { let w = s.batch[r.n(s.batch.count)]; s.leaveOut(w); log.append("leaveOut \(w.subject)"); usedLeaveOut = true }
                case 2:
                    s.undo(); log.append("undo")
                default:
                    let l = aLines[r.n(aLines.count)]; text += (text.isEmpty ? "" : " ") + l; syncHear(s, text); log.append(l)
                    if l != "Undo that." && l != "Pathfit report on January 19." && l != "Micropara quiz on January 22." { checkOneStep = true }
                }
            }
            // Where the last action was a single hand edit or a single spoken order, one undo restores the signature before it
            if checkOneStep && sig(s) != prevSig {
                let afterLast = sig(s)
                s.undo()
                if sig(s) != prevSig {
                    auditFail = "single-step undo mismatch seq=\(seq) ops=\(log.joined(separator: " | "))\n  before \(prevSig)\n  after  \(afterLast)\n  undone \(sig(s))"
                    break
                }
            }
            let ended = seq % 2 == 0; if ended { shutTalk(s); log.append("shut") }
            var n = 0, trail: [String] = [sig(s)]
            while n < 25 { s.undo(); n += 1; let g = sig(s); if g != trail.last { trail.append(g) } }
            if sig(s) != start {
                auditFail = "\(ended ? "after talk" : "during talk") seq=\(seq) ops=\(log.joined(separator: " | "))\n  trail \(trail.joined(separator: "\n        "))"
                break
            }
            if !usedLeaveOut && !text.contains("Undo that.") {
                for (say, sub) in [("Pathfit report", "Pathfit"), ("Micropara quiz", "Micro")] where text.contains(say) && !s.batch.contains(where: { $0.subject.hasPrefix(sub) }) {
                    auditFail = "spoken deadline vanished seq=\(seq) ops=\(log.joined(separator: " | "))"
                    break
                }
                if auditFail != nil { break }
            }
            if s.talk != nil { shutTalk(s) }
        }
        expect("7: \(seqCount) interleaved talk/edit/leaveOut/undo sequences return to exact start" + (auditFail.map { "\n  " + $0 } ?? ""), auditFail == nil)
    }
}
