import SwiftUI
import Accelerate

// Rambling: she says what is due in any order, and it is listed the way her sheet writes it, to look over before it is added.

// What turns her voice into words. The rest of the app knows only this much of it, so another recognizer can take the place of the one in Voice.swift.
protocol Ears: AnyObject {
    // Opens the microphone. Everything heard since then is told on the main thread, all of it each time.
    // Speech files the Mac still has to download come first, with how much of them is there.
    func open(fetching: @escaping (Double) -> Void, told: @escaping (Heard) -> Void, lost: @escaping () -> Void) async throws
    // Closes it, and returns what was heard with the last words
    func close() async -> Heard
    var sound: Sound { get }
}
// What was said, and the words at its end that may still change
struct Heard: Equatable { var said: [Word] = [], saying: [Word] = []; var whole: [Word] { said + saying } }
// Why nothing can be heard
enum Deaf: Error, Equatable {
    case refused, missing, unready, broken(String)
    var title: String { switch self { case .refused: "The microphone is switched off for this app"; case .missing: "There is no microphone"; case .unready: "This Mac has no English speech files yet"; case .broken: "Listening does not work" } }
    var reason: String {
        switch self {
        case .refused: "To say what is due, allow Nursing Baddies to use the microphone in System Settings, under Privacy & Security. What you say stays on this Mac."
        case .missing: "Connect one, or choose it in System Settings under Sound, and try again. You can still write everything down."
        case .unready: "The Mac downloads them once, for all apps. Connect to the internet and try again. You can still write everything down."
        case .broken(let why): "The part of the app that turns speech into words could not be opened. You can still write everything down. \(why)"
        }
    }
}

// How loud it was over the last seconds, for the rule that moves with her voice
final class Sound {
    static let beat = 0.1, kept = 120
    private static let loudCap = 50
    private let lock = NSLock()
    private var levels = [Float](repeating: 0, count: kept), levelsHead = 0, levelsCount = 0
    private var loud = [Float](repeating: 0, count: loudCap), loudHead = 0, loudCount = 0
    private var last = CACurrentMediaTime()
    // Measured between the quietest and the loudest of the last seconds, so a faint microphone moves the rule as well as a strong one
    func add(_ pcm: [Float]) {
        let db = 20 * log10(max(vDSP.rootMeanSquare(pcm), 1e-6))
        lock.withLock {
            loud[loudHead] = db
            loudHead = (loudHead + 1) % Sound.loudCap
            if loudCount < Sound.loudCap { loudCount += 1 }
            var lo = loud[0], hi = loud[0]
            for i in 1..<loudCount { let v = loud[i]; if v < lo { lo = v }; if v > hi { hi = v } }
            let floor = max(lo, -75), top = max(hi, floor + 24)
            let lv = min(max((db - floor - 6) / (top - floor - 6), 0), 1)
            levels[levelsHead] = lv
            levelsHead = (levelsHead + 1) % Sound.kept
            if levelsCount < Sound.kept { levelsCount += 1 }
            last = CACurrentMediaTime()
        }
    }
    func clear() { lock.withLock { levelsHead = 0; levelsCount = 0; loudHead = 0; loudCount = 0 } }
    // The newest last, and how long ago that was
    var recent: (levels: [Float], ago: Double) {
        lock.withLock {
            var out: [Float] = []
            if levelsCount > 0 {
                out.reserveCapacity(levelsCount)
                let start = (levelsHead - levelsCount + Sound.kept) % Sound.kept
                if start + levelsCount <= Sound.kept {
                    out.append(contentsOf: levels[start..<(start + levelsCount)])
                } else {
                    out.append(contentsOf: levels[start..<Sound.kept])
                    out.append(contentsOf: levels[0..<(levelsCount - (Sound.kept - start))])
                }
            }
            return (out, CACurrentMediaTime() - last)
        }
    }
}

// The microphone is open. Her words are kept as they were understood, for the line she would write on.
struct Talk: Equatable { enum Stage { case opening, listening, ending }; var stage = Stage.opening, words = "", fetched: Double? }
// What she said that gives nothing new: deadlines the sheet has already, and sentences without one
struct Aside: Codable, Equatable { var here: [UUID] = [], left: [String] = [] }

// A place in what she said. The recognizer still corrects earlier words, so it is found again by the words before it.
struct Mark {
    private let count: Int, tail: [String], onward: Bool
    private static func bare(_ w: Word) -> String { w.text.lowercased().filter { $0.isLetter || $0.isNumber } }
    static func ends(_ w: Word) -> Bool { ".!?".contains(w.text.last ?? " ") && Pattern.find("^\\W*(?:\\d*[ap]\\.?m|\\p{L})\\.$", in: w.text) == nil }
    // Onward: the sentence is not finished, and its rest belongs before this place too
    init(_ w: [Word], _ n: Int, onward: Bool = false) { count = n; tail = w[..<n].suffix(4).map(Mark.bare); self.onward = onward }
    func place(in w: [Word]) -> Int {
        let low = w.map(Mark.bare); var at = min(count, w.count)
        search: for k in stride(from: tail.count, to: 0, by: -1) { for d in 0...(k > 1 ? 6 : 2) { for j in [count - d, count + d] where j >= k && j <= w.count && low[(j - k)..<j].elementsEqual(tail.suffix(k)) { at = j; break search } } }
        if onward { while at < w.count, at == 0 || !Mark.ends(w[at - 1]) { at += 1 } }; return at
    }
}

// Everything she has said is read again with every few words. This keeps a deadline the same one from reading to reading, with what she changes on it by hand.
struct Tally {
    // What stood on the list before she spoke, and what she has said about it since
    private(set) var kept: [Work]; private var told: [UUID: Work] = [:]
    private var read: [Work] = [], listed: [Work] = [], orders = 0
    // Deadlines of the planner that an order changed or deletes. Orders come from finished sentences, so they never wait for a second reading.
    private var ordered: [Work] = [], gone: Set<UUID> = [], planned: Set<UUID> = []
    // Those on the list that are to be deleted, before she spoke and now
    private(set) var marked: Set<UUID>, erasing: Set<UUID>
    // The new deadline her last words were about
    private(set) var spoken: UUID?
    // A deadline as she left it by hand. Only the facts she changed are kept from it.
    var mine: [UUID: Work] = [:] { didSet { for w in mine.values { keep(w) }; mine = [:]; edits += 1; rest() } }
    private var hands: [UUID: [Int: Hand]] = [:]
    // How deadlines of an earlier talk were heard, before she corrected them
    private var earlier: [UUID: Work] = [:]
    var out: Set<UUID> = [] { didSet { if out != oldValue { edits += 1; rest() } } }
    // Everything that was listed at some time. What else is on the list came there another way and stays.
    private(set) var ever: Set<UUID>
    // Still: she has paused, and all of it was read as finished
    var heard = Heard(), unread = false, reading = false, still = false, ended = false, last = Date.now
    // The words of the last reading, and whether its last sentence was open
    var taken: (heard: Heard, open: Bool) = (Heard(), false)
    // After a change by hand: the list as she left it, and how far she had spoken. An order behind that place is about this list, not about what was heard.
    struct Base { let list: [Work], erased: Set<UUID>, from: Mark }
    private(set) var base: Base?
    // Where reading begins once an order was carried out on such a list, where she pressed Undo, and how often anything of this was changed
    private(set) var start: Mark?; var undone: [Mark] = []; private(set) var version = 0
    // One start of the microphone, and the work of opening it. The next start waits for that.
    let id = UUID(); var opening: Task<Void, Never>?
    // Behind which words the orders stand that can still be taken back, the last one last, and how many there were up to a place, so nothing is counted twice
    var orderly: [Int] = [], counts: [String: Count] = [:], learned: [Vocabulary.Lesson] = [], wording = (heard: "", shown: ""); private(set) var edits = 0
    struct Count { let orders: Int, back: Int }
    // The sentence that led to the question on show. The next talk begins with it, so the answer finds its question.
    var asking = ""
    // Subjects that got another name since. Everything heard before holds the old one, and an undone name goes out again.
    private var renamed: [Store.Renamed] = []
    mutating func follow(_ names: [Store.Renamed]) {
        guard names != renamed else { return }; let same = zip(names, renamed).prefix { $0 == $1 }.count
        let steps = renamed[same...].reversed().map { Store.Renamed(from: $0.to, to: $0.from, term: $0.term) } + names[same...]; renamed = names; version += 1; edits += 1
        func now(_ w: Work) -> Work { Store.renamed(w, steps) }
        kept = kept.map(now); told = told.mapValues(now); read = read.map(now); listed = listed.map(now); ordered = ordered.map(now); earlier = earlier.mapValues(now)
        hands = hands.mapValues { $0.mapValues { Hand(read: now($0.read), left: now($0.left), orders: $0.orders) } }; base = base.map { Base(list: $0.list.map(now), erased: $0.erased, from: $0.from) }
    }
    mutating func rest() {
        let w = taken.heard.whole; var n = w.count, onward = false
        if taken.open, n > 0, !Mark.ends(w[n - 1]) {
            let first = (w[..<n].lastIndex(where: Mark.ends) ?? -1) + 1
            if Store.isOrder(w[first...].map(\.text).joined(separator: " ")) { n = first } else { onward = true }
        }
        version += 1; base = Base(list: list, erased: erasing.subtracting(out), from: Mark(w, n, onward: onward))
    }
    mutating func begin(from b: Base) {
        for w in b.list { earlier[w.id] = asHeard(w.id) }; let ids = Set(b.list.map(\.id))
        kept = b.list; marked = b.erased; start = b.from; base = nil; hands = [:]; orders = 0; read.removeAll { ids.contains($0.id) }; listed.removeAll { ids.contains($0.id) }; ever.formUnion(ids)
    }
    // Commits the store's current batch/erased at the end of the transcript read so far
    mutating func commit(list: [Work], erased: Set<UUID>) {
        let w = taken.heard.whole; var n = w.count, onward = false
        if taken.open, n > 0, !Mark.ends(w[n - 1]) {
            let first = (w[..<n].lastIndex(where: Mark.ends) ?? -1) + 1
            if Store.isOrder(w[first...].map(\.text).joined(separator: " ")) { n = first } else { onward = true }
        }
        let ids = Set(list.map(\.id))
        for item in list { earlier[item.id] = asHeard(item.id) }
        kept = list; marked = erased; erasing = erased; ordered = []; gone = []; told = [:]; read = []; listed = []; hands = [:]; orders = 0
        start = Mark(w, n, onward: onward); base = nil; ever.formUnion(ids); version += 1; edits += 1
    }
    init(_ kept: [Work] = [], erased: Set<UUID> = [], after old: Tally? = nil) {
        self.kept = kept; ever = Set(kept.map(\.id)); marked = erased.intersection(ever); erasing = marked
        for w in kept { earlier[w.id] = old?.asHeard(w.id) }
    }
    private var raw: [Work] { let o = Set(ordered.map(\.id)); return kept.filter { !gone.contains($0.id) }.map { told[$0.id] ?? $0 } + listed.filter { !o.contains($0.id) } + ordered }
    var list: [Work] { raw.filter { !out.contains($0.id) }.map(merged) }
    // What waited before she spoke, as it stands now
    var waiting: [Work] { kept.filter { !out.contains($0.id) }.map(merged) }
    // A new deadline the way it was heard. One from the planner was not heard but written.
    func asHeard(_ id: UUID) -> Work? { earlier[id] ?? listed.first { $0.id == id && !planned.contains(id) } }

    // One fact she changed: how it was read then, and how she left it
    private struct Hand { let read: Work, left: Work, orders: Int }
    private struct Part { let same: (Work, Work) -> Bool, set: (inout Work, Work) -> Void, words: Bool }
    private static func part<T: Equatable>(_ k: WritableKeyPath<Work, T>, words: Bool = false) -> Part { Part(same: { $0[keyPath: k] == $1[keyPath: k] }, set: { $0[keyPath: k] = $1[keyPath: k] }, words: words) }
    private static let parts = [part(\.title, words: true), part(\.note, words: true), part(\.part), part(\.type), part(\.priority), part(\.time), part(\.lead), part(\.files),
                                Part(same: { $0.subject == $1.subject && $0.term == $1.term }, set: { $0.subject = $1.subject; $0.term = $1.term }, words: false),
                                Part(same: { $0.due == $1.due && $0.loose == $1.loose }, set: { $0.due = $1.due; $0.loose = $1.loose }, words: false),
                                Part(same: { $0.status == $1.status && $0.doneOn == $1.doneOn }, set: { $0.status = $1.status; $0.doneOn = $1.doneOn }, words: false)]
    private static let note = 1
    // Her hand counts until she says something else about the same fact. A title or note is read a little differently each time, so there only an order counts as something else.
    private func merged(_ r: Work) -> Work {
        var w = r
        for (i, h) in hands[r.id] ?? [:] {
            if Tally.parts[i].same(r, h.read) || Tally.parts[i].words && h.orders == orders { Tally.parts[i].set(&w, h.left) }
            // What an order adds to a note stands behind hers
            else if i == Tally.note, r.note.hasPrefix(h.read.note) { w.note = [h.left.note, r.note.dropFirst(h.read.note.count).trimmingCharacters(in: CharacterSet(charactersIn: " ;"))].filter { !$0.isEmpty }.joined(separator: "; ") }
        }
        return w
    }
    private mutating func keep(_ w: Work) {
        guard let r = raw.first(where: { $0.id == w.id }) else { return }; let shown = merged(r)
        for (i, p) in Tally.parts.enumerated() where !p.same(shown, w) { hands[w.id, default: [:]][i] = Hand(read: r, left: w, orders: orders) }
    }

    // Returns what is in the planner already. A deadline comes or goes once two readings agree, so a word misheard for a moment never flickers over the sheet.
    mutating func take(_ r: Ramble, among sheet: [Work], last: Bool = false) -> [UUID] {
        var used: Set<UUID> = [], here: [UUID] = [], new: [Work] = [], met: [UUID: UUID] = [:]
        let waiting = Set(kept.map(\.id)), known = sheet.filter { !waiting.contains($0.id) }, sheetByID = Dictionary(sheet.map { ($0.id, $0) }) { a, _ in a }, changed = Dictionary(r.changed.map { ($0.id, $0) }) { $1 }
        // One that waits and is in the planner too stays in sight, or deleting it would only forget its change
        erasing = marked.subtracting(changed.keys).union(r.erased.intersection(sheetByID.keys)); gone = r.erased.subtracting(sheetByID.keys); told = [:]
        // The way it is in the planner there is nothing left to do about it
        for w in kept { if let now = changed[w.id] { if sheetByID[w.id] == now { gone.insert(w.id) } else { told[w.id] = now } } }
        ordered = known.compactMap { w in r.erased.contains(w.id) ? w : changed[w.id].flatMap { $0 == w ? nil : $0 } }
        let free = (kept + known).filter { !erasing.contains($0.id) && !gone.contains($0.id) }.map { told[$0.id] ?? changed[$0.id] ?? $0 }
        let freeCores = free.map { ($0, $0.done ? nil : Tally.core($0.title)) }
        for w in r.works {
            guard let (old, now) = Tally.matchPrecomputed(w, moved: r.moved.contains(w.id), among: freeCores, excluding: used) else { new.append(w); continue }
            used.insert(old.id); met[w.id] = old.id
            if waiting.contains(old.id) { told[old.id] = now } else if let i = ordered.firstIndex(where: { $0.id == old.id }) { ordered[i] = now } else if now == old { here.append(old.id) } else { new.append(now) }
        }
        planned = Set(known.map(\.id)); let next = Tally.follow(read, new, fixed: planned), agree = last || r.orders > orders || next.map(\.id) == read.map(\.id)
        for (a, b) in zip(new, next) { met[a.id] = b.id }; spoken = r.now.map { met[$0] ?? $0 }
        orders = r.orders; read = next; listed = agree ? next : listed.map { l in next.first { $0.id == l.id } ?? l }; ever.formUnion(list.map(\.id)); return here
    }
    // In a pause there is no second reading to wait for
    mutating func settle() { listed = read; ever.formUnion(list.map(\.id)) }

    // The same deadline in two readings: first those that still say the same, then the others by their place. One from the sheet keeps its own identity.
    static func follow(_ old: [Work], _ new: [Work], fixed: Set<UUID>) -> [Work] {
        var out = new, free = old.filter { !fixed.contains($0.id) }, open = new.indices.filter { !fixed.contains(new[$0].id) }
        func pair(_ same: (Work, Int) -> Bool) { open.removeAll { i in guard let j = free.firstIndex(where: { same($0, i) }) else { return false }; out[i].id = free.remove(at: j).id; return true } }
        pair { $0.title == new[$1].title && $0.course == new[$1].course && $0.type == new[$1].type && $0.due == new[$1].due }
        pair { $0.title == new[$1].title && $0.subject == new[$1].subject }
        pair { $0.subject == new[$1].subject && $0.type == new[$1].type && $0.due == new[$1].due }
        pair { w, i in old.indices.contains(i) && old[i].id == w.id }
        return out
    }

    // MARK: Is it written down already?

    // Words that only say what kind of thing it is, so they tell no two of them apart
    private static let plain = "^(?:\(Sorter.Kind.strong)|long|short|surpri[sz]e|pop|lab|rle|lec|lecture)$"
    // Different words for one thing
    private static let meant = ["b4": "before", "purchase": "buy", "order": "buy", "hw": "homework"]
    private typealias Core = (own: [String], plain: Bool, numbers: Set<String>)
    private static func core(_ title: String) -> Core {
        let words = title.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { !["the", "a", "an", "of", "for", "and", "on", "in", "to", "my", "our", "own", "with", "s", "p", "sa", "ng", "na"].contains($0) }.map { meant[$0] ?? $0 }
        let own = words.filter { Pattern.find(plain, in: $0) == nil }; return (own, own.isEmpty, Set(own.filter { $0.allSatisfy(\.isNumber) }))
    }
    // Long words may have been misheard a little
    private static func same(_ a: String, _ b: String) -> Bool { a == b || min(a.count, b.count) > 3 && a.first == b.first && Hearing.apart(Hearing.sound(a), Hearing.sound(b)) <= (min(a.count, b.count) > 5 ? 0.34 : 0) }
    // The deadline she means, and what it is with the words just said. What the sheet has stays; only what is new about it is taken over.
    static func match(_ w: Work, moved: Bool, among all: [Work]) -> (old: Work, now: Work)? {
        matchPrecomputed(w, moved: moved, among: all.map { ($0, $0.done ? nil : core($0.title)) }, excluding: [])
    }
    private static func matchPrecomputed(_ w: Work, moved: Bool, among all: [(Work, Core?)], excluding used: Set<UUID>) -> (old: Work, now: Work)? {
        let mine = core(w.title), dated = w.due != nil || !w.loose.isEmpty
        func close(_ o: Work, _ theirs: Core) -> Double? {
            let shared = mine.own.count { a in theirs.own.contains { same(a, $0) } }
            // One may say more than the other. When each says something of its own they are two: a drug study of the heart is not one of the kidneys.
            let alike = shared > 0 && shared == min(mine.own.count, theirs.own.count) && (mine.numbers.isEmpty || theirs.numbers.isEmpty || mine.numbers == theirs.numbers), either = mine.plain || theirs.plain
            let parts = w.part.isEmpty || o.part.isEmpty || o.part.localizedCaseInsensitiveContains(w.part), typed = !w.type.isEmpty && w.type == o.type
            guard parts, w.subject == o.subject && w.term == o.term || alike && shared > 1 && (w.subject.isEmpty || o.subject.isEmpty), typed || shared > 1 || alike && (w.type.isEmpty || o.type.isEmpty), alike || either && typed else { return nil }
            // On another day it is another deadline, unless she said that the day has changed
            if w.due != nil, o.due != nil, w.due != o.due, !moved { return nil }
            return (w.due != nil && w.due == o.due ? 4 : 0) + (mine.plain == theirs.plain ? 1 : 0) + (w.part == o.part ? 0.5 : 0) + Double(shared) / Double(max(mine.own.count + theirs.own.count - shared, 1))
        }
        let fits = all.compactMap { (o, c) -> (Work, Core, Double)? in
            guard !o.done, !used.contains(o.id), let c, let score = close(o, c) else { return nil }
            return (o, c, score)
        }.sorted { $0.2 > $1.2 }
        // "A quiz in Ethics", without a day, could be any of several
        guard let first = fits.first, dated || !mine.plain || fits.count == 1 else { return nil }
        let old = first.0, oldCore = first.1
        var now = old
        if dated, old.due == nil || moved { if w.due != nil { now.due = w.due; now.loose = "" } else if moved || old.loose.isEmpty { now.due = nil; now.loose = w.loose } }
        if !w.time.isEmpty { now.time = w.time }; if old.note.isEmpty { now.note = w.note }; if old.priority == "Medium" { now.priority = w.priority }
        if old.status == "Not Started" { now.status = w.status }; if oldCore.plain, !mine.plain { now.title = w.title }
        return (old, now)
    }
}

extension Store {
    // So many seconds without a new word, or this many in all, and the microphone closes by itself
    static let patience = 20.0, longest = 900.0

    // How often it looks for the first sound before it goes on without
    private static let warming = 25
    // The microphone was asked for and does not hear yet. The first time that takes the Mac many seconds.
    // Whether undoSaid() has an order left to take back
    var canUndoSaid: Bool { talk?.stage != .ending && !tally.orderly.isEmpty && (talk != nil || batch.contains { tally.ever.contains($0.id) }) }
    var isWarming: Bool { talk?.stage == .opening }

    func beginTalk() {
        guard talk == nil, let ears else { return }
        // A line that is written already goes onto the list first
        let t = typed(draft), list = t.hits.isEmpty ? t.ghosts : []
        let asked = question.isEmpty || batch.isEmpty && toast?.text != question ? "" : question, before = tally
        clear(); withAnimation(Motion.step) { viewing = nil; open = nil; cursor = nil; unfolded = nil; batch = list; talk = Talk() }; ghost = UUID(); tally = Tally(list, erased: erased, after: before); tally.asking = asked.isEmpty ? "" : before.asking
        renamed = []; vocabulary = Vocabulary(terms, items, lessons); toast = nil; spoken = nil; understoodLast = ""; question = asked; let id = tally.id
        // Started, stopped and started again while the Mac still gets ready: each start acts only for itself, one after the other
        func isMine() -> Bool { tally.id == id && talk?.stage == .opening }
        tally.opening = Task { @MainActor in
            await before.opening?.value; guard isMine() else { return }
            do {
                try await ears.open(fetching: { if isMine() { self.talk?.fetched = $0 } }, told: { if self.tally.id == id { self.hear($0) } }, lost: { if self.tally.id == id { self.endTalk() } })
                // Open is not hearing yet: the first sound has to have come through
                for _ in 0..<Store.warming where isMine() && ears.sound.recent.levels.isEmpty && !tally.unread { try? await Task.sleep(for: .seconds(0.02)) }
                // She may have changed her mind while the Mac was asking for the microphone
                guard isMine() else { _ = await ears.close(); return }
                withAnimation(Motion.flow) { talk?.stage = .listening }; tally.last = .now; follow(); Task { await watch(id) }
            } catch { if isMine() { withAnimation(Motion.step) { talk = nil }; deaf = error as? Deaf ?? .missing } }
        }
    }
    func endTalk() {
        guard let t = talk, t.stage != .ending else { return }
        if t.stage == .opening { return withAnimation(Motion.step) { talk = nil } }
        withAnimation(Motion.flow) { talk?.stage = .ending }
        let id = tally.id, prevOpening = tally.opening, closing = ears
        let closeTask = Task { @MainActor in await prevOpening?.value; return await closing?.close() }
        tally.opening = Task { @MainActor in _ = await closeTask.value }
        Task { @MainActor in
            guard let h = await closeTask.value, tally.id == id else { return }; var r: Reading, known: (Int, [Renamed], [Term])
            // Read in the background as well, and once more if she changed something meanwhile
            repeat { tally.follow(renamed); known = (tally.version, renamed, terms); let read = reader(h, open: false); r = await Task.detached(priority: .userInitiated) { autoreleasepool { read() } }.value } while tally.id == id && known != (tally.version, renamed, terms)
            if tally.id == id { take(r, of: h, open: false, last: true); close(r.ramble) }
        }
    }
    // She may speak while she reads in another app. The Mac would slow this one down as soon as its window is covered.
    func stayAwake(_ on: Bool) { busy.map(ProcessInfo.processInfo.endActivity); busy = on ? ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Listening") : nil }
    // Nothing listens behind her back: a closed window, a dark screen and another user at the Mac end it
    func endTalkWhenAway() {
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in self?.flush() }
        let mac = NSWorkspace.shared.notificationCenter
        for (from, name) in [(NotificationCenter.default, NSWindow.willCloseNotification), (mac, NSWorkspace.willSleepNotification), (mac, NSWorkspace.screensDidSleepNotification), (mac, NSWorkspace.sessionDidResignActiveNotification)] {
            // Of the app's windows only the one with the sheet has a toolbar
            from.addObserver(forName: name, object: nil, queue: .main) { [weak self] n in if (n.object as? NSWindow).map({ $0.toolbar != nil }) ?? true { self?.endTalk() } }
        }
    }
    // "That's all" ends it as well, once nothing follows
    @MainActor private func watch(_ id: UUID) async {
        let began = Date.now
        while tally.id == id, talk?.stage == .listening {
            try? await Task.sleep(for: .seconds(0.3)); let quiet = Date.now.timeIntervalSince(tally.last)
            if quiet > 0.6, !tally.unread, !tally.reading, !tally.still {
                // The last sentence was open until now. An order in it is carried out only once it is finished.
                tally.still = true; if tally.heard.saying.isEmpty { tally.settle(); relist() } else { tally.unread = true; follow() }
            }
            if tally.ended && quiet > 1.2 || quiet > Store.patience || Date.now.timeIntervalSince(began) > Store.longest { endTalk() }
        }
    }

    func hear(_ h: Heard) { guard talk != nil, h != tally.heard else { return }; tally.heard = h; tally.last = .now; tally.still = false; tally.unread = true; follow() }
    // Read in the background, so the line keeps moving: one reading at a time, always of the newest words
    private func follow() {
        guard talk?.stage == .listening, tally.unread, !tally.reading else { return }; tally.unread = false; tally.reading = true; tally.follow(renamed)
        let id = tally.id, names = renamed, snapshotTerms = terms, still = tally.still, version = tally.version, heard = tally.heard, open = !still && !heard.saying.isEmpty, read = reader(heard, open: open)
        Task.detached(priority: .userInitiated) { let r = read(); await MainActor.run {
            guard self.tally.id == id else { return }; self.tally.reading = false
            // She went on while the pause was read, or changed something by hand: that reading knows nothing of it
            if version != self.tally.version || names != self.renamed || snapshotTerms != self.terms { self.tally.unread = true } else if self.talk?.stage == .listening, still == self.tally.still { self.take(r, of: heard, open: open, last: still) }
            self.follow()
        } }
    }
    // A reading, the list it is about if she changed that by hand, and where its orders stand
    private struct Reading { var ramble: Ramble, base: Tally.Base?, orderly: [Int] = [], counts: [String: Tally.Count] = [:], wording = (heard: "", shown: "") }
    private func reader(_ h: Heard, open: Bool) -> () -> Reading {
        // A subject that was renamed while she speaks still answers to its old name
        let reused = renamed.contains { n in self.terms.contains { $0.id == n.term && $0.subjects.contains { $0.name.lowercased() == n.from.lowercased() } } }
        let terms = Store.alsoCalled(terms, renamed), words = renamed.isEmpty ? vocabulary : Vocabulary(terms, items, lessons), day = today, planner = opened, tally = tally, all = h.whole
        return {
            var counts = tally.counts, wording = tally.wording; let start = tally.start?.place(in: all) ?? 0
            // Reuse words.read results within this reading pass so identical slices are only decoded once
            var readSlice: [Int: [Int: String]] = [:]
            func readWords(_ lo: Int, _ hi: Int) -> String {
                if lo >= hi { return "" }
                if let s = readSlice[lo]?[hi] { return s }
                let s = words.read(Array(all[lo..<hi]))
                readSlice[lo, default: [:]][hi] = s
                return s
            }
            func line(_ from: Int, _ to: Int, _ places: [Int], _ marked: [Work]) -> String {
                var text = from == 0 ? [tally.asking] : [], at = from
                for p in places { let part = readWords(at, p); if !part.isEmpty { text.append(part + (Mark.ends(all[p - 1]) ? "" : ".")) }; text.append("Undo that."); at = p }
                text.append(readWords(at, to)); let line = text.filter { !$0.isEmpty }.joined(separator: " "); return marked.isEmpty ? line : Store.keeping(line, marked, planner + tally.waiting, Sorter(today: day, terms: terms))
            }
            func read(_ from: Int, _ list: [Work], _ marked: Set<UUID>) -> Reading {
                let places = tally.undone.map { $0.place(in: all) }.filter { $0 > from }.sorted(), waiting = list.filter { marked.contains($0.id) }, text = line(from, all.count, places, waiting), said = readWords(from, all.count)
                let isOpen = open && places.last != all.count
                var r = ramble(text, today: day, terms: terms, list: list, planner: planner, open: isOpen, marked: marked)
                // Only what she said now is shown as her words
                if said != text { r.words = tally.wording.heard == said ? tally.wording.shown : Hearing.mend(Hearing.tidy(said), terms) }; if from == start { wording = (said, r.words) }
                // Seed count cache for the full text when it matches what orders() would ask for
                if places.isEmpty && !isOpen {
                    let key = "\(from) \(tally.version) \(tally.edits) \(marked.count) \(list.count) \(text)"
                    counts[key] = Tally.Count(orders: r.orders, back: r.told == "Went one step back" ? 1 : r.told == "Took back everything" ? .max : 0)
                }
                return Reading(ramble: r, base: nil, orderly: orders(from, list, marked, waiting, places, r))
            }
            // Where the orders stand. Their number only grows from sentence to sentence, so equal numbers need no look between them.
            func orders(_ from: Int, _ list: [Work], _ marked: Set<UUID>, _ waiting: [Work], _ places: [Int], _ r: Ramble) -> [Int] {
                guard r.orders > places.count else { return [] }
                var ends = all.indices.filter { $0 >= from && Mark.ends(all[$0]) }.map { $0 + 1 }, found: [Int] = []; if !open, all.count > from, ends.last != all.count { ends.append(all.count) }
                func count(_ n: Int) -> Tally.Count {
                    let text = line(from, n, [], waiting), key = "\(from) \(tally.version) \(tally.edits) \(marked.count) \(list.count) \(text)"; if let c = counts[key] { return c }
                    let r = ramble(text, today: day, terms: terms, list: list, planner: planner, marked: marked), c = Tally.Count(orders: r.orders, back: r.told == "Went one step back" ? 1 : r.told == "Took back everything" ? .max : 0); counts[key] = c; return c
                }
                func look(_ i: Int, _ j: Int, _ less: Int) {
                    guard i <= j else { return }; let c = count(ends[j]); guard c.orders > less else { return }
                    if i < j { let half = (i + j) / 2; look(i, half, less); return look(half + 1, j, count(ends[half]).orders) }
                    // "Undo that" has taken one back already
                    if c.back > 0 { found.removeLast(min(c.back, found.count)) } else { found += Array(repeating: ends[i], count: c.orders - less) }
                }
                if counts.count > 400 { counts = [:] }; look(0, ends.count - 1, 0); for p in places { if let i = found.lastIndex(of: p) { found.remove(at: i) } }; return found
            }
            func result(_ r: Reading) -> Reading { var r = r; r.counts = counts; r.wording = wording; return r }
            let from = start, whole = read(from, tally.waiting, tally.marked)
            guard let b = tally.base else { return result(whole) }; let at = b.from.place(in: all); guard at < all.count, at >= from else { return result(whole) }
            // "Make it high priority" is about something said before, which only the whole knows
            let first = Hearing.sentences(readWords(at, all.count)).first ?? ""; if Store.isOrder(first), Pattern.find("\\b(?:it|that|this|them)\\b", in: first) != nil, whole.ramble.orders > 0, !whole.ramble.told.hasPrefix("Nothing") { return result(whole) }
            var late = read(at, b.list, b.erased); if late.ramble.told.hasPrefix("Nothing") || (!reused && late.ramble.orders == 0 && late.ramble.asks.isEmpty) { return result(whole) }
            late.base = b; late.ramble.words = whole.ramble.words; return result(late)
        }
    }
    // "Keep the Ethics exam" about one that is to be deleted brings it back, and adds no second one
    private static func keeping(_ text: String, _ marked: [Work], _ there: [Work], _ sorter: Sorter) -> String {
        func pool(_ w: [Work]) -> [Candidate] { w.map { Candidate(aim: .listed($0.id), work: $0, spoken: -1) } }
        func fits(_ s: String, _ all: [Candidate]) -> Bool { if all.isEmpty { return false }; if case .none = find(s, among: all, turn: 0, sorter: sorter) { return false }; return true }
        let ids = Set(marked.map(\.id)), all = pool(marked), others = pool(there.filter { !ids.contains($0.id) })
        // Another day for one that was to be deleted: it stays after all
        let text = Pattern.change("(^|[.!?] )((?:move|change|reschedule|postpone|push|set) ((?:the|my|our) [^.!?,;]+?) to )(?=[^.!?]+)", in: text) { p in fits(p[3], all) && !fits(p[3], others) ? "\(p[1])Bring back \(p[3]). \(p[2])" : nil }
        return Pattern.change("(^|[.!?,;] |\\b(?:and|but|no|please|actually|so|okay|ok) )(?:keep|leave|(?:don['\u{2019}]t|do not) (?:delete|remove|erase)) ([^.!?,;]+)", in: text) { p in fits(p[2], all) ? "\(p[1])bring back \(p[2])" : nil }
    }
    static func renamed(_ w: Work, _ names: [Renamed]) -> Work { var w = w; for n in names where n.term == w.term && n.from == w.subject { w.subject = n.to }; return w }
    private static func alsoCalled(_ terms: [Term], _ names: [Renamed]) -> [Term] {
        var terms = terms
        for (i, n) in names.enumerated() {
            let now = names[(i + 1)...].reduce(n.to) { $1.term == n.term && $1.from == $0 ? $1.to : $0 }
            guard let t = terms.firstIndex(where: { $0.id == n.term }), !terms[t].subjects.contains(where: { ([$0.name] + $0.short).contains { $0.lowercased() == n.from.lowercased() } }), let k = terms[t].subjects.firstIndex(where: { $0.name == now }) else { continue }
            terms[t].subjects[k].short += [n.from.lowercased()] + Subject.initials(n.from)
        }
        return terms
    }
    private func take(_ r: Reading, of h: Heard, open: Bool, last: Bool) {
        let prevOrderly = r.base != nil ? 0 : tally.orderly.count
        let prevBatch = batch, prevErased = erased
        tally.taken = (h, open); tally.orderly = r.orderly; tally.counts = r.counts; tally.wording = r.wording; if let b = r.base { tally.begin(from: b) }; take(r.ramble, last: last)
        if !undoing, r.orderly.count > prevOrderly {
            let prevMap = Dictionary(prevBatch.map { ($0.id, $0) }) { $1 }, nextMap = Dictionary(batch.map { ($0.id, $0) }) { $1 }
            // In the order of the list, so undo brings them back as they stood
            var seen = Set<UUID>(); let touched = (prevBatch + batch).map(\.id) + prevErased.union(erased)
            let deltas = touched.filter { seen.insert($0).inserted }.compactMap { id -> Store.WorkDelta? in
                let b = prevMap[id], a = nextMap[id], we = prevErased.contains(id), ne = erased.contains(id)
                return b != a || we != ne ? Store.WorkDelta(id: id, before: b, after: a, wasErased: we, nowErased: ne) : nil
            }
            recordSpoken(deltas)
        }
    }
    // What a reading gives, held against the list and the planner
    func take(_ r: Ramble, last: Bool = false) {
        // Keep subjects that exist now (handles reused and swapped names); only follow old rename entries for absent names
        func route(_ w: Work) -> Work {
            guard !w.subject.isEmpty, !terms.contains(where: { $0.id == w.term && $0.subjects.contains { $0.name == w.subject } }) else { return w }
            return Store.renamed(w, renamed)
        }
        var r = r; r.works = r.works.map(route); r.changed = r.changed.map(route); tally.follow(renamed); tally.learned = r.lessons
        tally.ended = r.ended; aside = Aside(here: tally.take(r, among: opened, last: last), left: r.left); if talk?.words != r.words { talk?.words = r.words }; relist()
        let now = tally.spoken.flatMap { isNew($0) ? $0 : nil }
        if spoken != now || understoodLast != r.told || question != r.asks { withAnimation(Motion.flow) { spoken = now; understoodLast = r.told; question = r.asks } }
        // "Add everything" is carried out in finish(), with the last words
        if r.adds, tally.still || tally.heard.saying.isEmpty, talk?.stage == .listening { endTalk() }
    }
    private func relist() {
        let now = tally.list + batch.filter { !tally.ever.contains($0.id) }, gone = erased.subtracting(tally.ever).union(tally.erasing)
        guard now != batch || gone != erased else { return }; withAnimation(Motion.flow) { erased = gone; if now != batch { batch = now } else { save() } }
    }

    // The microphone is closed and the list waits for her. Nothing she said is lost: without a deadline in it, it stands on the line as if she had written it.
    func finish(_ h: Heard) { tally.follow(renamed); let r = reader(h, open: false)(); take(r, of: h, open: false, last: true); close(r.ramble) }
    func finish(_ r: Ramble) { take(r, last: true); close(r) }
    private func close(_ r: Ramble) {
        let said = Hearing.sentences(r.words); withAnimation(Motion.step) { talk = nil; spoken = nil }
        // Only the unanswered clause carries over. Earlier orders already changed the list.
        tally.asking = r.pending
        if r.adds, !batch.isEmpty { return addAll(r.lessons) }
        // Learned only now: during the talk a lesson would rewrite the order it came from
        let new = Vocabulary.learn(r.lessons, into: lessons), taught = new.all == lessons ? "" : new.says
        if !taught.isEmpty { change(nil) { _ in }; lessons = new.all; save() }
        if !batch.isEmpty { AccessibilityNotification.Announcement("\(count(batch.count).raised) on the list. \(promise ?? "")").post(); if !taught.isEmpty { say(taught) }; return }
        let here = standing(aside), answer = r.asks.isEmpty ? r.told : r.asks; aside = Aside()
        if !taught.isEmpty { say([here, taught].filter { !$0.isEmpty }.joined(separator: ". ")) }
        // There is no list to say it under. It stays until something else is said, because she may have to answer.
        else if !answer.isEmpty { withAnimation(Motion.fade) { toast = Toast(text: answer, undo: false) }; AccessibilityNotification.Announcement(answer).post() }
        else if !here.isEmpty { say(here, undo: false) } else if r.adds { say("There is nothing to add", undo: false) } else if r.words.isEmpty { say("Nothing was heard", undo: false) }
        else {
            // An order or an answer is no deadline, so it never stands on the line
            let all = said, rest = r.orders > 0 ? [] : all.filter { !Store.isOrder($0) && !Store.isAnswer($0) }, words = rest.count == all.count ? r.words : rest.joined(separator: " ")
            if words.isEmpty { say("Nothing was changed", undo: false) } else { draft = [words, draft].filter { !$0.isEmpty }.joined(separator: " ") }
        }
    }
    private static func isAnswer(_ s: String) -> Bool { Pattern.find("^\\W*(?:(?:okay|ok|no|yes|i mean(?:t)?|delete|for|on|oh|um) ?,? )*(?:(?:the|that|this) (?:(?:first|second|third|last|other|latter|former|earlier|later|\\w+) )?ones?\\b|(?:the )?(?:first|second|third|last|latter|former|both|neither|none|all)(?: (?:one|of them))?[ .,!]*$)", in: s) != nil }
    static func isOrder(_ s: String) -> Bool { Pattern.find("^\\W*(?:(?:okay|ok|so|no|wait|actually|sorry|and|then|now|also|please|just|(?:can|could) you|you can)[ ,]+)*(?:delete|undo|erase|remove|cancel|rename|bring back|bring .+ back|move|change|replace|make (?:it|that|the)|reschedule|postpone|scratch|start over|never ?mind|add .+ to (?:the|my|it)|add to)\\b", in: s) != nil }
    // Under the list: what needed no line of its own
    func standing(_ a: Aside) -> String { let all = a.here.compactMap { i in items.first { $0.id == i } }; return all.isEmpty ? "" : "Already in your planner: " + all.map { "\($0.heading) (\(dated($0)))" }.joined(separator: ", ") }
    func unlisted(_ a: Aside) -> String { a.left.isEmpty ? "" : "Not used: " + a.left.map { "\u{201C}\($0)\u{201D}" }.joined(separator: ", ") }

    // Takes back the last order on the list. False if there is none, and then any other undo may follow.
    // Everything is read again each time, so "Undo that" is put behind the sentence with the order and stays there.
    func undoSaid() -> Bool {
        guard canUndoSaid, let n = tally.orderly.last else { return false }; let (h, open) = tally.taken, before = tally.learned
        let wasUndoing = undoing; undoing = true; defer { undoing = wasUndoing }
        tally.undone.append(Mark(h.whole, n)); tally.rest(); tally.follow(renamed); let r = reader(h, open: open)(); take(r, of: h, open: open, last: true); tally.rest()
        if !wasUndoing { dropTopSpoken(); if !said.isEmpty { said.removeLast() } }
        if talk != nil { tally.unread = true; follow() }
        if understoodLast.isEmpty { withAnimation(Motion.flow) { understoodLast = "Went one step back" } }
        // What was learned from it goes too
        let gone = before.filter { !r.ramble.lessons.contains($0) }; if talk == nil, lessons.contains(where: gone.contains) { lessons.removeAll(where: gone.contains); save() }
        return true
    }

    // MARK: The list

    func isNew(_ id: UUID) -> Bool { batch.contains { $0.id == id } }
    // What the sheet has of a deadline that the list would change
    func former(_ w: Work) -> Work? { isNew(w.id) ? items.first { $0.id == w.id } : nil }
    func leaveOut(_ w: Work) {
        // One of several she is still typing: the others become a list
        guard isNew(w.id) else { let rest = typed(draft).ghosts.filter { !isNew($0.id) && $0.id != w.id }; clear(); if !rest.isEmpty { ghost = UUID(); withAnimation(Motion.step) { batch += rest } }; return }
        change(threwAway([w]), list: true) { _ in }; take(off: [w.id])
    }
    func leaveAllOut() { guard !batch.isEmpty else { return }; change(threwAway(batch), list: true) { _ in }; take(off: batch.map(\.id)) }
    // What is in the planner stays there, only what was to happen to it goes
    private func threwAway(_ all: [Work]) -> String { let kept = all.allSatisfy { former($0) != nil }, what = all.count == 1 ? "\u{201C}\(all[0].heading)\u{201D}" : spelled(all.count); return kept ? "Kept \(what) as \(all.count == 1 ? "it was" : "they were")" : "Threw away \(what)" }
    func addAll(_ said: [Vocabulary.Lesson] = []) {
        let all = batch, rest = all.filter { !erased.contains($0.id) }, old = Set(items.map(\.id)), new = rest.filter { !old.contains($0.id) }.map(\.id)
        guard !all.isEmpty else { return }
        // Read before the list is empty. What she corrected by hand on a new deadline is a lesson too.
        let learned = Vocabulary.learn(said + rest.flatMap { w in tally.asHeard(w.id).map { Vocabulary.lessons(from: $0, to: w, terms) } ?? [] }, into: lessons)
        add(all, list: true)
        // Both are one step to undo, so they are said together
        if learned.all != lessons { lessons = learned.all; say([toast?.text ?? "", learned.says].filter { !$0.isEmpty }.joined(separator: ". ")) }
        justAdded.formUnion(new); take(off: all.map(\.id))
    }
    // Without a list Today is open again by itself
    private func take(off ids: [UUID]) {
        tally.out.formUnion(ids); erased.subtract(ids); if let s = spoken, ids.contains(s) { spoken = nil }; withAnimation(ids.count > 1 ? Motion.step : Motion.flow) {
            if let open, ids.contains(open) { self.open = nil }; if case .work(let id) = cursor, ids.contains(id) { cursor = nil }
            batch.removeAll { ids.contains($0.id) }; if batch.isEmpty, talk == nil { aside = Aside(); understoodLast = ""; question = ""; if unfolded == .today { unfolded = nil } }
        }
    }
}
