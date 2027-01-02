import SwiftUI

// What the typed words mean: a new deadline, or some that are already written down
struct Typed: Equatable {
    var ghosts: [Work] = [], hits: [UUID] = [], tokens: [Range<String.Index>] = []
    // How many deadlines match, also while a new one is being written, and the chosen place among them
    var matches = 0, at = 0
    var hit: UUID? { hits.indices.contains(at) ? hits[at] : nil }
    // What Return will act on
    var chosen: UUID? { hit ?? ghosts.first?.id }
}

extension Store {
    // A date, or a subject and a type, makes a new deadline, shown on its day. Anything else lists what matches,
    // with the same words as a new deadline in the last place.
    func typed(_ text: String) -> Typed {
        guard text.contains(where: { !$0.isWhitespace }) else { return Typed(ghosts: batch) }
        let r = read(text, today: today, terms: terms), new = proposed(text, r), ghosts = new.enumerated().map { i, w in var w = w; w.id = ghost(i); return w }, tokens = new.count > 1 ? understoodWords(text) : r.tokens
        // While a list waits, the line goes onto it
        if !batch.isEmpty { return Typed(ghosts: batch + ghosts, tokens: tokens) }
        let all = matches(text).map(\.id), adds = all.isEmpty || r.hasDate || r.hasSubject && r.hasType, at = min(picked ?? (adds ? all.count : 0), all.count)
        return Typed(ghosts: ghosts, hits: adds && picked == nil ? [] : all, tokens: tokens, matches: all.count, at: at)
    }
    // The deadlines of a line keep their identities while she types, by their place in it
    private func ghost(_ n: Int) -> UUID { var id = ghost.uuid; id.15 &+= UInt8(truncatingIfNeeded: n); return UUID(uuid: id) }

    // What a line adds. With several parts it is sorted the way her rambling is, otherwise its words stay as they are.
    func proposed(_ text: String, _ one: Reading? = nil) -> [Work] {
        guard text.count > 2 else { return [] }; let all = sort(text); if !all.isEmpty { return all }
        let w = (one ?? read(text, today: today, terms: terms)).work; return w.title.isEmpty ? [] : [w]
    }
    private static let between = "[,;:.]\\s+(?:(?:and|then|tapos)\\s+)?|\\s(?:and|then|tapos|saka)\\s"
    // Words that may go, because a column says the same or they only join the others
    private static let joining = "very|really|super|important|urgent|priority|high|low|medium|already|started|deadline|submit|pass|finish|with|from|this|that|have|there|will|need|next|week|until|before|then|also|tapos|pages?|items?"
    private func sort(_ text: String) -> [Work] {
        guard Pattern.find(Store.between, in: text) != nil else { return [] }
        if sorted.day != today || sorted.terms != terms || sorted.lines.count > 8 { sorted = (today, terms, [:]) }; if let known = sorted.lines[text] { return known }
        // What is only written, never said: "tue", "tom", and a priority without the word
        let days = ["sun": "Sunday", "mon": "Monday", "tue": "Tuesday", "wed": "Wednesday", "thu": "Thursday", "fri": "Friday", "sat": "Saturday", "tom": "tomorrow", "tmr": "tomorrow"]
        var line = Pattern.change("\\b(sun|mon|tues?|wed|thur?s?|fri|sat|tom|tmrw?)\\b\\.?", in: text) { days[String($0[1].lowercased().prefix(3))] }
        line = Pattern.swap("\\b((?:very )?(?:high|low))(?=\\s*(?:[,;.]|$))", "$1 priority", in: line); line = Hearing.tidy(line)
        let all = ramble(line, today: today, terms: terms).works; var good = !all.isEmpty
        if all.count > 1 {
            // Every one has two of day, subject and type, and no two are the same. Otherwise a comma is only a comma.
            let kinds = Pattern.all(Pattern.words(Sorter.Kind.strong), in: line).count
            good = all.allSatisfy { w in [w.due != nil || !w.loose.isEmpty, !w.subject.isEmpty, !w.type.isEmpty].count { $0 } > 1 } && Set(all.map { "\($0.course)|\($0.type)|\(dated($0))" }).count == all.count && all.count <= max(kinds, Set(all.map(\.subject)).count, Set(all.map(dated)).count)
        }
        // Nothing she wrote may get lost by it
        var rest = line; for t in understoodWords(line).sorted(by: { $0.lowerBound > $1.lowerBound }) { rest.removeSubrange(t) }
        let kept = all.map { "\($0.title) \($0.note) \($0.time)" }.joined(separator: " ").lowercased()
        if Pattern.all("[\\p{L}]{4,}|\\d+", in: rest).contains(where: { let w = rest[$0].lowercased(); return !kept.contains(w) && Pattern.find("^(?:\(Store.joining))$", in: w) == nil }) { good = false }
        sorted.lines[text] = good ? all : []; return good ? all : []
    }
    private func understoodWords(_ text: String) -> [Range<String.Index>] {
        var out: [Range<String.Index>] = [], from = text.startIndex
        for cut in Pattern.all(Store.between, in: text) + [text.endIndex..<text.endIndex] {
            let part = String(text[from..<cut.lowerBound]), before = text[..<from].utf16.count
            out += read(part, today: today, terms: terms).tokens.compactMap { t in let n = NSRange(t, in: part); return Range(NSRange(location: before + n.location, length: n.length), in: text) }; from = cut.upperBound
        }
        return out
    }
    // The sheet follows after a short pause, so it stays still while she is still typing a word
    func listen() {
        picked = nil; let text = draft
        if text.isEmpty { withAnimation(Motion.flow) { heard = ""; cursor = nil }; return }
        Task { @MainActor in try? await Task.sleep(for: .seconds(0.22)); if draft == text { follow() } }
    }
    private func follow() { withAnimation(Motion.flow) { heard = draft; let t = typed(draft); cursor = t.hits.isEmpty ? nil : t.chosen.map { .work($0) } } }

    // Several lines are several deadlines
    func wrote(_ text: String) {
        if !text.contains(where: \.isNewline) { draft = text; return }
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if lines.count < 2 { draft = lines.first ?? ""; return }
        let new = lines.flatMap { proposed($0) }
        draft = ""; withAnimation(Motion.step) { if batch.isEmpty { question = ""; understoodLast = "" }; toast = nil; unfolded = nil; batch += new }
    }
    func clear() { withAnimation(Motion.flow) { draft = ""; heard = ""; picked = nil; cursor = nil } }
    // The new line keeps its place and identity, so it only changes from proposed to written
    func submit() {
        let t = typed(draft)
        if draft.isEmpty { if !batch.isEmpty { addAll() } }
        else if !batch.isEmpty { withAnimation(Motion.flow) { batch = t.ghosts; clear(); ghost = UUID() } }
        else if let h = t.hit { clear(); approach(h) }
        else if !t.ghosts.isEmpty { withAnimation(Motion.flow) { add(t.ghosts); clear(); ghost = UUID(); t.ghosts.lazy.compactMap(\.due).first.map(stay) } }
    }
    // The week or month that opened for a typed day stays open. A week at the edge of a month belongs to the month on show.
    private func stay(_ d: Date) {
        guard page == .week || page == .month else { return }
        let now = showing, near = Weeks.of(now).contains(Weeks.start(d)), to = !near || monthStart(d) == monthStart(now) ? d : max(Weeks.start(d), monthStart(now))
        if !near || page == .week && Weeks.start(to) != Weeks.start(now) { flip(to: to) }
    }
    // The deadline the caret stands before, if it does
    var chosen: Work? { if let open { work(open) } else if case .work(let id) = pointed { work(id) } else { nil } }

    // From line to line and through the deadlines of the unfolded one, for the arrow keys. An open deadline hands over to the next.
    func step(_ n: Int, in stops: [Stop]) {
        let t = typed(draft)
        if t.matches > 0, !draft.isEmpty { picked = min(max(t.at + n, 0), t.matches); follow(); return }
        guard !stops.isEmpty else { return }
        let i = (open.map { .work($0) } ?? pointed).flatMap(stops.firstIndex).map { $0 + n } ?? (n > 0 ? 0 : stops.count - 1)
        // Above the first line the caret is back where she writes
        if i < 0, open == nil { withAnimation(Motion.flow) { cursor = nil }; return }
        let next = stops[min(max(i, 0), stops.count - 1)]
        if open != nil, case .work(let id) = next { if id != open { approach(id) } } else { withAnimation(Motion.flow) { open = nil; cursor = next } }
    }
    // Return and the right arrow go into what the caret stands before, the left arrow comes out of it again
    func enter() {
        switch pointed {
        case .work(let id): if open != id { approach(id) }
        case .line(.week(let d)) where page == .week || page == .month: choose(d); withAnimation(Motion.step) { cursor = .line(.day(showing)) }
        case .line(let p) where adds(p): begin(blank: p)
        case .line(let p): if p != unfolded { unfold(p); withAnimation(Motion.step) { cursor = first(on: p).map { .work($0) } ?? .line(below(p)) } }
        case nil: break
        }
    }
    // On a band without work Return begins a new row
    private func adds(_ p: Place) -> Bool { takesBlank(p) && (page == .home || page == .days || p == unfolded) && !items.contains { $0.done && place($0) == p } }
    func leave() {
        if open != nil { return back() }
        guard case .work(let id) = cursor, let w = work(id), unfolded != nil else { if unfolded != nil { back() }; return }
        let p = w.done || page == .week || page == .month ? place(w) : unfolded!; back(); withAnimation(Motion.step) { cursor = .line(p) }
    }
    // An unfolded semester is only a heading, so the caret goes on to its first subject
    private func below(_ p: Place) -> Place {
        guard case .semester(let t) = p else { return p }
        return plan(Grid(width: 1200, height: 800), Typed()).stops.lazy.compactMap { if case .line(let l) = $0 { l } else { nil } }.first { switch $0 { case .subject(_, t), .adding(t): true; default: false } } ?? p
    }
    private func first(on p: Place) -> UUID? {
        plan(Grid(width: 1200, height: 800), Typed()).stops.compactMap { if case .work(let id) = $0 { id } else { nil } }.first { id in work(id).map { place($0) == p } ?? false }
    }

    // What Return will do, in the words beside the line
    var promise: String? {
        if let w = work(carrying) { return landing.map { offer(w, $0) } ?? "Let go to leave it" }
        if let fetching { return fetching }
        // The first time this can take a while, and nothing is heard until then
        if talk?.stage == .opening { return "Getting ready to listen" }
        // Without a list there is no place under it for these
        if talk != nil { return batch.isEmpty ? [question, understoodLast, standing(aside)].first { !$0.isEmpty } ?? "Return when you are done" : "Return when you are done" }
        if draft.isEmpty {
            if batch.isEmpty { return nil }; if open != nil { return "Return closes it" }; if blank != nil { return "Return keeps it" }; if let cursor { if case .work = cursor { return "Return opens it" } else if case .line(let p) = cursor, adds(p) { return "Return adds to it" } else { return "Return unfolds it" } }
            return returning
        }
        let t = typed(draft), n = t.ghosts.count - batch.count; if !batch.isEmpty { return n > 0 ? "Return puts \(them(n)) on the list" : nil }
        if t.hit != nil { return "Return opens it" }
        if n > 1 { return "Return adds \(them(n)) to your planner" }
        return t.ghosts.first.map { w in isBound(w) ? "Return adds it under Today" : w.due.map { "Return adds it to \($0.says("EEEE, MMMM d"))" } ?? "Return adds it without a date" }
    }
    // What letting go over a line does
    private func offer(_ w: Work, _ p: Place) -> String {
        if p == place(w) || p == .new && isNew(w.id) { return "Let go to leave it here" }
        switch p {
        case .today: return "Let go to work on it today"
        case .day(let d): return "Let go to move it to \(d.says("EEEE, MMMM d"))"
        case .undated: return "Let go to take off its date"
        case .done: return "Let go to mark it as done"
        case .subject(let s, _): return s.isEmpty ? "Let go to take off its subject" : "Let go to move it to \(s)"
        default: return "This line cannot take it"
        }
    }
}

// The one place she types. It holds the keyboard whenever nothing else is being written in, so she never has to click first.
final class Nib: NSTextView {
    static weak var current: Nib?
    var press: ((NSEvent) -> Bool)?
    override func keyDown(with e: NSEvent) { if hasMarkedText() || press?(e) != true, isEditable { super.keyDown(with: e) } }
    // A click on the line ends whatever was open, so the caret is always where the next letter goes
    var wake: (() -> Void)?
    override func mouseDown(with e: NSEvent) { wake?(); super.mouseDown(with: e) }
    // An open file has the keyboard to itself, so its pages can be scrolled with the keys
    var rests = false
    // Whether no text has the keyboard: nothing at all, or a button
    private static func isFree(_ w: NSWindow) -> Bool { w.firstResponder === w || w.firstResponder?.className.contains("HostingView") == true }
    // Called whenever the window's keyboard changes hands. If nobody took it, it comes back here.
    // With keyboard navigation switched on, Tab also goes to buttons, and those keep it.
    static func settle() {
        let e = NSApp.currentEvent; if NSApp.isFullKeyboardAccessEnabled, e?.type == .keyDown, e?.keyCode == tab { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { if let n = current, !n.rests, let w = n.window, isFree(w) { w.makeFirstResponder(n) } }
    }
    static let tab: UInt16 = 48, forButtons: Set<UInt16> = [tab, 49, 36, 76]
    // A letter typed while a button has the keyboard goes to the line all the same
    static func takes(_ e: NSEvent) -> Bool {
        guard let n = current, !n.rests, let w = n.window, e.window === w, isFree(w), !forButtons.contains(e.keyCode), e.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return false }
        w.makeFirstResponder(n); n.keyDown(with: e); return true
    }
    static func take() { if let n = current { n.window?.makeFirstResponder(n) } }
    // Styles from other apps stay behind
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }
}

struct Writing: NSViewRepresentable {
    // So many rows it grows to before it scrolls
    static let most = 3
    @Environment(Store.self) var store; @Environment(\.colorScheme) private var scheme; let size: CGFloat, stops: [Stop]
    func makeCoordinator() -> Hand { Hand() }
    func makeNSView(context: Context) -> Nib {
        let v = Nib(frame: .zero); v.delegate = context.coordinator; v.press = { [weak c = context.coordinator] in c?.press($0) ?? false }
        v.isRichText = false; v.importsGraphics = false; v.drawsBackground = false; v.allowsUndo = true; v.focusRingType = .none
        v.isAutomaticQuoteSubstitutionEnabled = false; v.isAutomaticDashSubstitutionEnabled = false; v.isAutomaticTextReplacementEnabled = false; v.isAutomaticSpellingCorrectionEnabled = false; v.isContinuousSpellCheckingEnabled = false
        v.textContainerInset = .zero; v.textContainer?.lineFragmentPadding = 0; v.textContainer?.widthTracksTextView = true; v.isVerticallyResizable = false; v.isHorizontallyResizable = false
        v.selectedTextAttributes = [.backgroundColor: NSColor(Color.caret).withAlphaComponent(0.25)]
        v.setAccessibilityLabel("Write a deadline, or find one")
        Nib.current = v; DispatchQueue.main.async { Nib.take() }
        return v
    }
    func updateNSView(_ v: Nib, context: Context) {
        let hand = context.coordinator; hand.store = store; hand.stops = stops; let dark = scheme == .dark
        hand.dress = { [size, store, weak hand] nib in guard let hand else { return }; Writing.dress(nib, size, store, dark: dark, hand: hand) }
        v.wake = { [store] in if store.open != nil || store.cursor != nil { withAnimation(Motion.step) { store.open = nil; if store.draft.isEmpty { store.cursor = nil } }; v.isEditable = true } }
        // There is one caret. While it stands before a line, or while she speaks, none blinks here.
        v.insertionPointColor = (store.cursor != nil || store.talk != nil) && store.draft.isEmpty ? .clear : NSColor(Color.caret)
        if v.string != store.draft { v.string = store.draft; v.setSelectedRange(NSRange(location: (store.draft as NSString).length, length: 0)); v.undoManager?.removeAllActions(withTarget: v.textStorage as Any); hand.lastDress = nil }
        v.isEditable = store.open == nil && store.viewing == nil; v.isSelectable = true; v.rests = store.viewing != nil
        hand.dress(v)
    }
    struct DressKey: Equatable { let text: String, size: CGFloat, terms: [Term], day: Date, dark: Bool }
    // The words it understood are underlined as she types them
    static func dress(_ v: Nib, _ size: CGFloat, _ store: Store, dark: Bool, hand: Hand) {
        guard let text = v.textStorage, !v.hasMarkedText() else { hand.lastDress = nil; return }
        let key = DressKey(text: v.string, size: size, terms: store.terms, day: store.today, dark: dark)
        if hand.lastDress == key, v.typingAttributes[.font] != nil { return }
        hand.lastDress = key
        let plain: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size), .kern: Ruler.tracking(size), .foregroundColor: NSColor(Color.ink)]
        let whole = NSRange(location: 0, length: text.length); v.typingAttributes = plain; text.beginEditing(); text.setAttributes(plain, range: whole)
        for t in store.typed(v.string).tokens { text.addAttributes([.underlineStyle: NSUnderlineStyle.single.rawValue, .underlineColor: NSColor(Color.caret)], range: NSRange(t, in: v.string)) }
        text.endEditing()
    }
    func sizeThatFits(_ p: ProposedViewSize, nsView v: Nib, context: Context) -> CGSize? {
        guard let w = p.width, w.isFinite, w > 0 else { return nil }
        let box = NSAttributedString(string: store.draft.isEmpty ? "A" : store.draft, attributes: [.font: NSFont.systemFont(ofSize: size), .kern: Ruler.tracking(size)]).boundingRect(with: NSSize(width: w, height: size * 12), options: [.usesLineFragmentOrigin, .usesFontLeading])
        return CGSize(width: w, height: min(ceil(box.height), size * 1.22 * CGFloat(Writing.most)) + 4)
    }

    @MainActor final class Hand: NSObject, NSTextViewDelegate {
        static let written = CharacterSet.alphanumerics.union(.punctuationCharacters).union(.symbols)
        var store: Store?, stops: [Stop] = [], dress: (Nib) -> Void = { _ in }, lastDress: DressKey?
        func textDidChange(_ n: Notification) { guard let store, let v = n.object as? Nib, !v.hasMarkedText() else { return }; store.wrote(v.string); if v.string != store.draft { v.string = store.draft }; dress(v) }
        // With nothing typed the same keys walk the sheet, open its lines and tick its deadlines
        func press(_ e: NSEvent) -> Bool {
            guard let s = store else { return false }
            let bare = s.draft.isEmpty
            if !e.modifierFlags.intersection([.command, .control, .option]).isEmpty { return false }
            switch e.keyCode {
            case 53: s.back(); return true
            // What is open is closed first, then the microphone. Only after that does Return add what she said.
            case 36, 76: if s.open != nil { s.back() } else if s.talk != nil { s.endTalk() } else if bare, s.cursor != nil || s.batch.isEmpty { s.enter() } else { s.submit() }; return true
            case 49 where s.talk != nil && s.open == nil: s.endTalk(); return true
            case 125: s.step(1, in: stops); return true
            case 126: s.step(-1, in: stops); return true
            case 124 where bare: s.enter(); return true
            case 123 where bare: s.leave(); return true
            case 49 where bare: if s.jotting { s.jot(" ") } else if let w = s.chosen { s.isNew(w.id) ? s.leaveOut(w) : s.tick(w) } else { s.enter() }; return true
            // With a deadline open, typing continues its note. Tab reaches everything else that takes the keyboard.
            case Nib.tab: if let w = Nib.current?.window { if e.modifierFlags.contains(.shift) { w.selectPreviousKeyView(nil) } else { w.selectNextKeyView(nil) } }; return true
            default:
                guard let c = e.characters, c.rangeOfCharacter(from: Hand.written) != nil else { return false }
                // A letter typed while she speaks ends the listening and goes to the line
                guard s.open != nil, s.viewing == nil else { s.endTalk(); return false }
                s.jot(c); return true
            }
        }
    }
}
