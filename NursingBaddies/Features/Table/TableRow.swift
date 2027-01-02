import SwiftUI

// The columns of one deadline beside its description. Each fact is changed where it stands, with one click.
// Its control is only there while the pointer, the caret or the open deadline is, so a page of sixty rows does not carry two hundred menus.
struct TableRow: View {
    @Environment(Store.self) var store; let w: Work, spot: Spot, grid: Grid, awake: Bool, fixed: Bool
    var body: some View {
        let c = grid.columns(spot.kind), says = spot.cells, live = !fixed && (awake || spot.form == .open)
        ZStack(alignment: .topLeading) {
            FactCell(text: says.subject, ask: says.subject == Store.whichSubject || says.subject.hasSuffix("which subject?"), empty: "Class", live: live, rows: 2, width: c.course.width) { AnyView(menu("Class: \(says.subject)") { SubjectChoices(w: w) }) }.offset(x: c.course.x - spot.x)
            Pill(text: says.kind, empty: "Type", tint: .calm, width: c.kind.width, live: live) { menu("Type: \(says.kind)") { TypeChoices(w: w) } }.offset(x: c.kind.x - spot.x, y: top)
            Pill(text: says.weight, tint: .of(.priority, says.weight), width: c.weight.width, live: live) { menu("Priority: \(says.weight)") { Choices(options: priorities, current: w.priority) { v in store.edit(w.id) { $0.priority = v } } } }.offset(x: c.weight.x - spot.x, y: top)
            Pill(text: says.state, tint: .of(.status, says.state), width: c.state.width, live: live) { menu("Status: \(says.state)") { Choices(options: statuses, current: w.status) { store.setStatus(w, $0) } } }.offset(x: c.state.x - spot.x, y: top)
            if let d = c.date { FactCell(text: says.due, ask: says.due == Store.whichDay, empty: "Date", live: live, rows: 2, width: d.width) { AnyView(pick("Date: \(says.due)")) }.offset(x: d.x - spot.x) }
            if let t = c.time { FactCell(text: says.time, ask: false, empty: "Time", live: live, rows: 1, width: t.width) { AnyView(pick("Time: \(says.time)")) }.offset(x: t.x - spot.x) }
            if let l = c.left { Words(text: says.left, size: Grid.small, on: spot.base, x: l.x - spot.x, width: l.width, tone: awake ? .ink : .soft).monospacedDigit().allowsHitTesting(false) }
            if let n = c.note, spot.form == .full { Words(text: says.note, size: Grid.small, on: spot.base, x: n.x - spot.x, width: n.width, rows: 3, leading: Grid.note).allowsHitTesting(false).transition(.late) }
        }.opacity(w.done ? 0.62 : 1)
    }
    // Pills stand on the middle of the capitals of the title
    private var top: CGFloat { spot.base - Grid.folded * Ruler.capital / 2 - Columns.pill / 2 }
    private func pick(_ name: String) -> some View { Button { store.dating = w.id } label: { Color.clear.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(name) }
    private func menu<C: View>(_ name: String, @ViewBuilder _ content: () -> C) -> some View { Menu { content() } label: { Color.clear.contentShape(Rectangle()) }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).accessibilityLabel(name) }
}

// A word with its color, and a small arrow that says it can be changed
struct Pill<Control: View>: View {
    let text: String; var empty = ""; let tint: Tint, width: CGFloat, live: Bool; @ViewBuilder let control: Control; @State private var hover = false
    var body: some View {
        HStack(spacing: 2) { Text(text.isEmpty ? empty : text).lineLimit(1).contentTransition(.opacity); Spacer(minLength: 0); Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold)).opacity(hover && live ? 1 : 0.55) }
            .font(.system(size: Grid.small)).foregroundStyle(tint.text.color).padding(.leading, 9).padding(.trailing, 7).frame(width: width, height: Columns.pill)
            .background { Capsule().fill(tint.fill.color).overlay { Capsule().strokeBorder(tint.text.color.opacity(hover && live ? 0.45 : 0), lineWidth: 1) } }.opacity(text.isEmpty && !live ? 0 : 1).accessibilityHidden(true)
            .overlay { if live { control } }.onHover { hover = $0 }.allowsHitTesting(live).animation(Motion.fade, value: hover).animation(Motion.fade, value: text)
    }
}

// A fact in words. Under the pointer it gets a line, and an empty one says what it is for.
struct FactCell: View {
    let text: String, ask: Bool, empty: String, live: Bool, rows: Int, width: CGFloat; let control: () -> AnyView; @State private var hover = false
    var body: some View {
        let blank = text.isEmpty, on = live || ask
        Words(text: blank ? empty : text, on: Grid.base, width: width, rows: rows, leading: Grid.note, tone: blank || ask ? .soft : .ink, change: .opacity).underline(ask || hover && on, color: hover ? .ink : .line).opacity(blank && !live ? 0 : 1).accessibilityHidden(true)
            .overlay { if on { control() } }.onHover { hover = $0 }.allowsHitTesting(on).animation(Motion.fade, value: hover).animation(Motion.fade, value: live)
    }
}
