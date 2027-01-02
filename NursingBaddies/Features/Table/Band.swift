import SwiftUI

// The tinted line that names a subject, a day or a list. Its table stands right under it.
struct BandRow: View {
    @Environment(Store.self) var store; let row: Row, grid: Grid; var goToPlanner = false; @State private var hover = false; @State private var naming = false
    static let prompt = "What is due? A type, a date and a priority are understood too."
    var subject: (name: String, term: Int)? { if case .subject(let n, let t) = row.id, !n.isEmpty { (n, t) } else { nil } }
    var body: some View {
        let wide = grid.right - grid.left, taking = row.taking || store.landing == row.id, awake = hover || store.cursor == .line(row.id)
        ZStack(alignment: .topLeading) {
            Color.band.frame(width: grid.width, height: Columns.high).contentShape(Rectangle()).contextMenu { commands }
            Rectangle().fill(taking ? Color.caret : .bandLine).frame(width: grid.width, height: taking ? 2 : 1).offset(y: Columns.high - (taking ? 2 : 1)).animation(Motion.fade, value: taking).allowsHitTesting(false)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                if naming, let s = subject { Field(prompt: "Name", text: s.name, width: 260) { store.rename(s.name, in: s.term, to: $0) } done: { naming = false } }
                else { Text(row.name).font(.system(size: Grid.folded)).lineLimit(1).layoutPriority(1).accessibilityLabel(row.spoken).accessibilityAddTraits(.isHeader).accessibilityActions { commands; if goToPlanner { Button("Go to your planner") { withAnimation(Motion.flow) { store.cursor = .line(store.page == .home ? .years : store.page == .days ? .today : .span) } } } } }
                if !row.detail.isEmpty { Text(row.detail).foregroundStyle(Color.bandSoft).lineLimit(1).contentTransition(.opacity).accessibilityHidden(true) }
                if !row.rest.isEmpty, row.id != .new { BandWord(store.unfolded == row.id ? "Hide \(row.rest)" : row.rest, line: true) { store.unfold(row.id) }.accessibilityHint(store.unfolded == row.id ? "Folds them again" : "Unfolds them") }
                Spacer(minLength: 0)
                if let s = subject, !naming {
                    Group { BandWord("Rename") { naming = true }; if store.count(of: s.name, in: s.term) == 0 { BandWord("Remove") { store.removeSubject(s.name, from: s.term) } } }.opacity(awake ? 1 : 0).animation(Motion.fade, value: awake).accessibilityHidden(true)
                }
                if store.takesBlank(row.id), !row.taking { BandWord("Add") { store.begin(blank: row.id) }.accessibilityLabel("Add to \(row.name)") }
            }.font(.system(size: Grid.small)).frame(width: wide, height: Columns.high).offset(x: grid.left)
            if row.blankAt > 0 {
                Field(prompt: BandRow.prompt, text: "", width: wide - Grid.hang) { store.keep($0, on: row.id) } done: { if store.blank == row.id { withAnimation(Motion.step) { store.blank = nil } } }
                    .offset(x: grid.left + Grid.hang, y: Ruler.top(Grid.folded, on: row.blankAt)).transition(.late)
                Circle().strokeBorder(Color.caret, lineWidth: 1.3).frame(width: Tick.size, height: Tick.size).offset(x: grid.left, y: row.blankAt - Grid.folded * Ruler.capital / 2 - Tick.size / 2).transition(.late).accessibilityHidden(true)
            }
            if !row.says.isEmpty, row.id != .new {
                HStack(spacing: 12) {
                    Text(row.says).foregroundStyle(Color.ink)
                    if row.id == .today, store.late.count >= Store.pile, store.sifting == nil { Button("Mark them all as done") { store.tickAll(store.late) }.buttonStyle(Quiet(strong: true)) }
                }.font(.system(size: Grid.text)).fixedSize().offset(x: grid.left + Grid.hang, y: Ruler.top(Grid.text, on: row.saysAt)).transition(.late)
            }
            if !row.early.isEmpty { early.transition(.late) }
            if row.id == .new {
                FrontWords(row: row, grid: grid).transition(.late)
                if !row.more.isEmpty { more.transition(.late) }
            }
        }
        .onHover { hover = $0 }.offset(y: row.y).accessibilityElement(children: .contain).accessibilitySortPriority(-Double(row.turn))
    }
    @ViewBuilder var commands: some View {
        if store.takesBlank(row.id) { Button("Add to \(row.name)") { store.begin(blank: row.id) } }
        if let s = subject { Button("Rename") { naming = true }; if store.count(of: s.name, in: s.term) == 0 { Button("Remove") { store.removeSubject(s.name, from: s.term) } } }
    }
    // What can be started before its day. Each name leads to its row.
    var early: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(Store.startEarly).foregroundStyle(Color.soft)
            ForEach(Array(row.early.enumerated()), id: \.element) { i, id in
                if let w = store.work(id) { HStack(spacing: 0) { Button { store.approach(id) } label: { Phrase(text: w.heading).lineLimit(1) }.buttonStyle(.plain).help("Go to it"); if i + 1 < row.early.count { Text(",").foregroundStyle(Color.soft) } } }
            }
            if !row.earlyMore.isEmpty {
                Menu { ForEach(row.earlyMore, id: \.self) { id in if let w = store.work(id) { Button("\(w.heading), \(store.dated(w))") { store.approach(id) } } } } label: { Phrase(text: "and \(store.spelled(row.earlyMore.count)) more") }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            }
        }.font(.system(size: Grid.text)).frame(width: grid.right - grid.left - Grid.hang, alignment: .leading).offset(x: grid.left + Grid.hang, y: Ruler.top(Grid.text, on: row.earlyAt))
    }
    // Under new deadlines: what the planner has already, and what was not taken for one
    var more: some View {
        VStack(alignment: .leading, spacing: 4) { ForEach(row.more, id: \.self) { Text($0).font(.system(size: Grid.small)).lineSpacing(Grid.note - Grid.small * Ruler.natural).lineLimit(Compositor.told).foregroundStyle(Color.soft) } }
            .frame(width: grid.right - grid.left - Grid.hang, alignment: .leading).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).offset(x: grid.left + Grid.hang, y: Ruler.top(Grid.small, on: row.moreAt))
    }
}

// A command on a band, in the color that can be read there
struct BandWord: View {
    let text: String, line: Bool, act: () -> Void; @State private var hover = false
    init(_ text: String, line: Bool = false, act: @escaping () -> Void) { self.text = text; self.line = line; self.act = act }
    var body: some View {
        Button(action: act) { Text(text).foregroundStyle(hover ? Color.ink : .bandSoft).underline(line || hover, color: hover ? .ink : .bandSoft).padding(6).contentShape(Rectangle()).padding(-6) }.buttonStyle(.plain).fixedSize().onHover { hover = $0 }.animation(Motion.fade, value: hover)
    }
}
