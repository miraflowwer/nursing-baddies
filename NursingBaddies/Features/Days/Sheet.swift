import SwiftUI

// How far the sheet is scrolled. Only the caret follows it, so scrolling does not draw the whole sheet again.
@Observable final class ScrollBox { var seen: CGFloat = 0 }

// The sheet. The plan says where every line stands; this draws them there and carries them to the next place.
struct Sheet: View {
    static let space = "sheet"
    @Environment(Store.self) var store; let grid: Grid, plan: Plan, typed: Typed; @Binding var tall: Tall?
    @State private var scroll = ScrollPosition(edge: .top); @State private var scrollBox = ScrollBox(); @State private var length: CGFloat = 0; @State private var pointer = Pointer()
    var body: some View {
        let fresh = Set(typed.ghosts.map(\.id)), works = Dictionary((store.items + typed.ghosts).map { ($0.id, $0) }) { $1 }, dimming = plan.edge != nil && !store.looksBehind(plan)
        ScrollView(.vertical) {
            ZStack(alignment: .topLeading) {
                Color.page.frame(width: grid.width, height: max(grid.height, length)).transaction { $0.animation = nil }
                    .onTapGesture(perform: letGo).gesture(WindowDragGesture()).accessibilityHidden(true)
                if let edge = plan.edge { Edge(at: edge, width: grid.width, height: max(grid.height, length)).transition(.late) }
                ForEach(plan.rows) { r in
                    let isFront = r.id == .new
                    Group { switch r.form { case .island: IslandRow(row: r, grid: grid); case .week: WeekRow(row: r, grid: grid, plan: plan); case .years: YearsRow(row: r, grid: grid); default: RowView(row: r, grid: grid, goToPlanner: dimming && isFront) } }
                        .accessibilityHidden(dimming && !isFront)
                        .transition(.turning)
                }
                ForEach(plan.order, id: \.self) { id in
                    if let w = works[id], let s = plan.lines[id] { Line(w: w, spot: s, grid: grid, fresh: fresh.contains(id), under: { plan.place(at: $0) }, tall: $tall).accessibilityHidden(dimming && s.on != .new).zIndex(store.carrying == id ? 2 : store.open == id ? 1 : 0).transition(.turning) }
                }
                ForEach(plan.copies.keys.sorted { plan.copies[$0]!.turn < plan.copies[$1]!.turn }, id: \.self) { id in if let w = works[id], let s = plan.copies[id] { CopyLine(w: w, spot: s).accessibilityHidden(dimming) } }
                if let edge = plan.edge { Veil(plan: plan, at: edge, width: grid.width, height: max(grid.height, length), pointer: pointer).zIndex(1.5).transition(.late) }
                Caret(at: plan.point(store.pointed, grid), grid: grid, scrolled: scrollBox)
            }
            .coordinateSpace(.named(Sheet.space))
            .onContinuousHover(coordinateSpace: .named(Sheet.space)) { phase in
                var s: Stop?, past = false; if case .active(let p) = phase, p.y > scrollBox.seen + grid.top { s = plan.stop(at: p, grid); past = plan.edge.map { p.y >= $0 } ?? false }
                if past != pointer.past { pointer.past = past }
                if s != store.hover { store.hover = s }
            }
        }
        .scrollPosition($scroll).scrollBounceBehavior(.basedOnSize).contentMargins(.top, grid.top + 2, for: .scrollIndicators)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y } action: { if store.carrying != nil { store.drift += $1 - $0 }; scrollBox.seen = $1 }
        .onChange(of: plan.height, initial: true) { settle() }
        // With her next words the caret goes back to what they are about
        .onChange(of: store.spoken) { if store.talk != nil, store.spoken != nil, store.open == nil, store.cursor != nil { withAnimation(Motion.flow) { store.cursor = nil } } }
        .onChange(of: focus) { reveal() }.onChange(of: store.page) { withAnimation(Motion.step) { scroll.scrollTo(edge: .top) } }.onChange(of: [typed.hits.isEmpty, store.batch.isEmpty, store.talk == nil]) { if store.talk == nil || store.batch.isEmpty { withAnimation(Motion.flow) { scroll.scrollTo(edge: .top) } } }
        .background { Swipe() }.task(id: store.carrying) { await follow() }
        .dropDestination(for: URL.self) { urls, _ in if let id = store.open { store.attach(urls, to: id) }; return store.open != nil && !urls.isEmpty }
    }

    // Carried to the edge of the window, a deadline takes the sheet along, so it can reach every line
    private static let edge: CGFloat = 44, pull: CGFloat = 7
    private func follow() async {
        var to = scrollBox.seen
        while store.carrying != nil, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(16)); guard let reach = store.reach else { continue }
            let at = reach.y + store.drift, y = at - scrollBox.seen, by = y > grid.height - Sheet.edge ? min(Sheet.pull, max(0, length - grid.height) - to) : y < grid.top + Sheet.edge ? max(-Sheet.pull, -to) : 0
            if abs(by) > 0.5 { to += by; scroll.scrollTo(y: to); store.pass(over: plan.place(at: CGPoint(x: reach.x, y: at))) } else { to = scrollBox.seen }
        }
    }
    // A longer sheet gets its room at once. A shorter one first moves back into view, so nothing jumps when the end comes nearer.
    private func settle() {
        let next = plan.height; if next >= length { length = next; return }
        let end = max(0, next - grid.height); if scrollBox.seen > end { withAnimation(Motion.step) { scroll.scrollTo(y: end) } }
        Task { @MainActor in try? await Task.sleep(for: .seconds(0.7)); if plan.height == next { length = next } }
    }
    // What was opened, or chosen with the arrow keys, is brought into view with as little movement as possible
    private struct Focus: Equatable { let open: UUID?, unfolded: Place?, cursor: Stop?, newest: UUID? }
    // While she speaks, the sheet goes along with the list
    private var focus: Focus { Focus(open: store.open, unfolded: store.unfolded, cursor: store.cursor, newest: store.talk == nil ? nil : store.spoken.flatMap { store.isNew($0) ? $0 : nil } ?? store.batch.last?.id) }
    private func reveal() {
        let area: (CGFloat, CGFloat)? = if let s = store.open.flatMap({ plan.lines[$0] }) { (s.y, s.height) }
            else if case .work(let id) = store.cursor, let s = plan.lines[id].flatMap({ $0.form == .folded ? plan.copies[id] ?? $0 : $0 }) { (s.y, s.height) }
            else if case .line(let p) = store.cursor, let r = plan.row(p) { (r.y, r.height) }
            else if case .line(.day(let d)) = store.cursor, let f = plan.slots.first(where: { $0.day == d })?.frame { (f.minY, f.height) }
            else if let s = focus.newest.flatMap({ plan.lines[$0] }) { (s.y, s.height) }
            else { store.unfolded.flatMap(plan.row).map { ($0.y, $0.height) } }
        guard let (y, h) = area else { return }
        let top = y - grid.top - 8, bottom = y + h - grid.height + 24
        if scrollBox.seen > top { withAnimation(Motion.step) { scroll.scrollTo(y: max(0, top)) } } else if scrollBox.seen < bottom { withAnimation(Motion.step) { scroll.scrollTo(y: min(top, bottom)) } }
    }
    // A click beside the lines first ends writing, then closes the open deadline
    private func letGo() {
        if let t = NSApp.keyWindow?.firstResponder as? NSText, !(t is Nib) { Nib.take(); return }
        if store.open != nil { store.back() } else if store.cursor != nil { withAnimation(Motion.flow) { store.cursor = nil } }
    }
}

// The one caret. It leaves the line she writes on and stands before whatever the arrow keys have chosen.
struct Caret: View {
    let at: CGPoint?, grid: Grid, scrolled: ScrollBox
    var body: some View {
        // Without a line it waits unseen on the rule she writes on
        let p = at ?? CGPoint(x: grid.left, y: scrolled.seen + grid.line), high = at == nil ? grid.pen : 18
        Capsule().fill(Color.caret).frame(width: 2, height: high).offset(x: p.x, y: p.y - high * 0.8).opacity(at == nil ? 0 : 1).allowsHitTesting(false).accessibilityHidden(true)
    }
}

// Everything on a line that is not a deadline: its rule, number, name and what it says beside its titles
struct RowView: View {
    @Environment(Store.self) var store; let row: Row, grid: Grid; var goToPlanner = false; @State private var naming = false
    var isOpen: Bool { row.form == .open }
    // Days are named beside their number, subjects and semesters at the edge of the sheet
    var beside: Bool { switch row.id { case .semester, .subject, .adding, .next: false; default: true } }
    var side: CGFloat { grid.title - grid.left - Grid.hang - Grid.gap }
    // VoiceOver reads a folded line as one, and what stands on an open one by itself
    var whole: Bool { row.form == .folded || row.form == .list }
    var body: some View {
        let awake = store.hover == .line(row.id) || store.cursor == .line(row.id), taking = row.taking || store.landing == row.id, wide = grid.right - grid.left
        ZStack(alignment: .topLeading) {
            touch(wide)
            if row.form != .head {
                // The first line hangs from the rule she writes on
                let first = row.y <= grid.top
                Rectangle().fill(awake && row.form == .folded ? Color.line : .hair).frame(width: wide, height: 1).opacity(first ? 0 : 1).animation(Motion.fade, value: awake).accessibilityHidden(true)
                rule(.ink, isOpen && !taking && !first, wide); rule(.caret, taking && !first, wide)
            }
            if !row.number.isEmpty {
                let size = isOpen ? grid.number : Grid.date
                // The large number hangs from the same height as the capitals beside it
                Words(text: row.number, size: size, on: row.base + (isOpen ? Ruler.capital * (size - Grid.title) : 0), x: isOpen ? -2 : 0).monospacedDigit().allowsHitTesting(false).accessibilityHidden(true)
            }
            name(awake || taking)
            // A semester without work can go again
            if row.form == .head, case .semester(let id) = row.id, !store.holds(id), store.terms.count > 1 { Button("Remove") { store.end(id) }.accessibilityLabel("Remove \(row.name)").font(.system(size: Grid.small)).buttonStyle(Quiet()).fixedSize().offset(x: grid.title - grid.left, y: Ruler.top(Grid.small, on: row.base)).transition(.late) }
            if isOpen { under.transition(.late) }
            if row.form == .folded {
                Group {
                    if !row.rest.isEmpty { Words(text: row.rest, on: row.base, x: grid.title - grid.left + row.restAt, tone: .soft) }
                    if !row.subject.isEmpty { Words(text: row.subject, on: row.base, x: grid.subject - grid.left, width: (row.due.isEmpty ? grid.right : grid.due - Grid.gap) - grid.subject, tone: awake || taking ? .ink : .soft, change: .opacity) }
                    if !row.due.isEmpty { Words(text: row.due, on: row.base, x: grid.due - grid.left, width: grid.right - grid.due, tone: awake || taking ? .ink : .soft, change: .opacity) }
                }.allowsHitTesting(false).animation(Motion.fade, value: awake).transition(.late)
            }
            if row.id == .new { if isOpen { FrontWords(row: row, grid: grid).transition(.late) } } else if !row.says.isEmpty { says.transition(.late) }
            if !row.more.isEmpty { more.transition(.late) }
        }
        .offset(x: grid.left, y: row.y)
        .accessibilityElement(children: whole ? .ignore : .contain).accessibilityLabel(whole ? row.spoken : "").accessibilityAddTraits(row.form == .folded ? .isButton : .isHeader).accessibilityAction { if row.id != .new { store.unfold(row.id) } }.accessibilitySortPriority(-Double(row.turn))
    }

    // A folded line opens wherever it is clicked. An open one folds again when its name is clicked.
    func touch(_ wide: CGFloat) -> some View {
        Color.clear.frame(width: row.form == .folded ? wide : side + Grid.gap, height: row.height).contentShape(Rectangle()).onTapGesture { if row.form != .list, row.id != .new { store.unfold(row.id) } }.transaction { $0.animation = nil }
            .help(row.form == .folded && !beside && Ruler.width(row.name, Grid.text) > grid.naming ? row.name : "").accessibilityHidden(true)
    }
    // The rule of an open line draws itself from the edge of the sheet
    func rule(_ color: Color, _ on: Bool, _ wide: CGFloat) -> some View { Rectangle().fill(color).frame(width: wide, height: 2).scaleEffect(x: on ? 1 : 0, y: 1, anchor: .leading).opacity(on ? 1 : 0).accessibilityHidden(true) }

    @ViewBuilder func name(_ awake: Bool) -> some View {
        let size = row.form == .head ? Grid.head : isOpen && !beside ? Grid.title : Grid.text
        if naming, case .subject(let old, let term) = row.id, isOpen {
            Field(prompt: "Name", text: old, width: side) { store.rename(old, in: term, to: $0) } done: { naming = false }.offset(y: Ruler.top(Grid.folded, on: row.base))
        } else {
            let soft = row.form == .folded && !awake && (beside || row.quiet)
            Words(text: row.name, size: size, on: row.base, x: beside ? grid.name - grid.left : 0, width: beside || row.form == .head ? nil : isOpen ? side : grid.naming, rows: isOpen ? 3 : 1, leading: 22, tone: soft ? .soft : .ink).allowsHitTesting(false).animation(Motion.fade, value: awake)
                .accessibilityLabel(row.spoken).accessibilityAddTraits(.isHeader)
                .accessibilityActions { if goToPlanner { Button("Go to your planner") { withAnimation(Motion.flow) { store.cursor = .line(store.page == .home ? .years : store.page == .days ? .today : .span) } } } }
        }
    }

    // Under the name of an open line: the rest of the date, or what can be done with the subject
    @ViewBuilder var under: some View {
        let first = row.base + Grid.step
        switch row.id {
        case .subject(let name, let term) where !name.isEmpty:
            HStack(spacing: 16) {
                Button("Rename") { naming = true }.accessibilityLabel("Rename \(name)")
                if store.count(of: name, in: term) == 0 { Button("Remove") { store.removeSubject(name, from: term) }.accessibilityLabel("Remove \(name)") }
            }.font(.system(size: Grid.small)).buttonStyle(Quiet()).opacity(naming ? 0 : 1).offset(y: Ruler.top(Grid.small, on: first + CGFloat(Ruler.rows(row.name, Grid.title, side, most: 3) - 1) * 22 + 2))
        case .adding(let term):
            Field(prompt: "Its name, then Return", text: "", width: grid.right - grid.title) { store.addSubject($0, to: term) } done: { if store.unfolded == row.id { store.unfold(row.id) } }.offset(x: grid.title - grid.left, y: Ruler.top(Grid.folded, on: row.base))
        case .next(let id):
            Field(prompt: "Write its subjects, separated by commas, then Return", text: "", width: grid.right - grid.title) { store.begin(id, $0.split(separator: ",").map(String.init)) } done: { if store.unfolded == row.id { store.unfold(row.id) } }.offset(x: grid.title - grid.left, y: Ruler.top(Grid.folded, on: row.base))
            // Not every year has a summer, so it is offered only where one can follow
            let summer = id / 10 * 10 - 10 + 3
            if id % 10 == 1, Term.valid(summer), !store.terms.contains(where: { $0.id >= summer }) { Button("Summer instead") { store.unfold(.next(summer)) }.font(.system(size: Grid.small)).buttonStyle(Quiet()).offset(y: Ruler.top(Grid.small, on: first + 24)) }
        default:
            ForEach(Array(row.under.enumerated()), id: \.offset) { i, s in Words(text: s, size: Grid.small, on: first + CGFloat(i) * Grid.note, x: grid.name - grid.left, tone: .soft).accessibilityHidden(true) }.allowsHitTesting(false)
        }
    }

    // Under new deadlines: what the sheet has already, and what was not taken for one
    var more: some View {
        VStack(alignment: .leading, spacing: 4) { ForEach(row.more, id: \.self) { Text($0).font(.system(size: Grid.small)).lineSpacing(Grid.note - Grid.small * Ruler.natural).lineLimit(Compositor.told).foregroundStyle(Color.soft) } }
            .frame(width: grid.right - grid.title, alignment: .leading).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).offset(x: grid.title - grid.left, y: Ruler.top(Grid.small, on: row.moreAt))
    }
    // A sentence among the deadlines
    var says: some View {
        HStack(spacing: 12) {
            if case .day = row.id, !row.empty { Button(row.says) { store.unfold(.today) }.font(.system(size: Grid.small)).buttonStyle(Quiet()) }
            else { Text(row.says).font(.system(size: row.empty ? Grid.title : Grid.small)).foregroundStyle(row.empty ? Color.ink : .soft) }
            if row.id == .today, !row.empty { Button("Mark them all as done") { store.tickAll(store.late) }.font(.system(size: Grid.small)).buttonStyle(Quiet(strong: true)) }
        }.fixedSize().offset(x: grid.title - grid.left, y: Ruler.top(row.empty ? Grid.title : Grid.small, on: row.saysAt))
    }
}

// Two fingers moved sideways go from days to subjects and back, as between any two pages on a Mac. Up and down still scrolls.
extension Store {
    // Two fingers sideways: the next year, week or month
    func turn(_ on: Bool) { switch page { case .home: turnYear(on); case .week, .month: turnSpan(on); case .days: break } }
}
struct Swipe: NSViewRepresentable {
    @Environment(Store.self) var store
    func makeCoordinator() -> Fingers { Fingers() }
    func makeNSView(context: Context) -> NSView { let v = NSView(); context.coordinator.start(over: v); return v }
    func updateNSView(_ v: NSView, context: Context) { context.coordinator.store = store }
    static func dismantleNSView(_ v: NSView, coordinator: Fingers) { coordinator.stop() }

    @MainActor final class Fingers {
        static let turn: CGFloat = 90
        var store: Store?; private var monitor: Any?, sum = CGSize.zero, ours = false, decided = false, turned = false
        func start(over v: NSView) {
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self, weak v] e in
                guard let self, let w = v?.window, e.window === w else { return e }; return self.take(e) ? nil : e
            }
        }
        func stop() { if let monitor { NSEvent.removeMonitor(monitor) }; monitor = nil }
        // Says whether the movement was sideways, so the sheet does not scroll with it
        func take(_ e: NSEvent) -> Bool {
            guard let store, store.viewing == nil, e.hasPreciseScrollingDeltas else { return false }
            if !e.momentumPhase.isEmpty { return ours }; if e.phase.isEmpty { return false }
            // To the left is negative, whichever way she has set her trackpad to scroll
            let x = e.scrollingDeltaX * (e.isDirectionInvertedFromDevice ? 1 : -1), y = e.scrollingDeltaY
            if e.phase.contains(.began) { sum = .zero; ours = false; decided = false; turned = false }
            sum.width += x; sum.height += y
            if !decided, abs(sum.width) + abs(sum.height) > 6 { decided = true; ours = abs(sum.width) > abs(sum.height) * 1.4 }
            guard ours else { return false }
            if !turned, abs(sum.width) > Fingers.turn { turned = true; if store.draft.isEmpty { store.turn(sum.width < 0) } }
            return true
        }
    }
}
