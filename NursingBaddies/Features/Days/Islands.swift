import SwiftUI

// A short list that stands on the empty page under Today, or the name of a week between the days
struct IslandRow: View {
    @Environment(Store.self) var store; let row: Row, grid: Grid
    var isWeek: Bool { if case .week = row.id { true } else { false } }
    // When everything is on show already there is nothing to unfold
    var unfolds: Bool { row.id == .undated || !row.rest.isEmpty || store.unfolded == row.id }
    var body: some View {
        ZStack(alignment: .topLeading) {
            if isWeek { Words(text: row.name, on: row.base, tone: .soft).allowsHitTesting(false).accessibilityAddTraits(.isHeader) }
            else {
                let taking = row.taking || store.landing == row.id
                Rectangle().fill(taking ? Color.caret : .ink).frame(width: row.width, height: 2).animation(Motion.fade, value: taking).accessibilityHidden(true)
                if unfolds { Button(row.name) { store.unfold(row.id) }.buttonStyle(Quiet(current: true)).font(.system(size: Grid.text)).fixedSize().offset(y: Ruler.top(Grid.text, on: row.base)).accessibilityLabel(row.spoken).accessibilityHint(store.unfolded == row.id ? "Folds it again" : "Unfolds it") }
                else { Words(text: row.name, on: row.base).allowsHitTesting(false).accessibilityLabel(row.spoken).accessibilityAddTraits(.isHeader) }
                beside
                if !row.rest.isEmpty { Button(row.rest) { store.unfold(row.id) }.buttonStyle(Quiet()).font(.system(size: Grid.small)).fixedSize().offset(x: Grid.hang, y: Ruler.top(Grid.small, on: row.restAt)).transition(.late) }
                if !row.says.isEmpty { Words(text: row.says, size: Grid.small, on: row.saysAt, x: Grid.hang, tone: .soft).allowsHitTesting(false).transition(.late) }
            }
        }
        .offset(x: row.x, y: row.y).accessibilityElement(children: .contain).accessibilitySortPriority(-Double(row.turn))
    }
    // Beside the names, which are the deadlines themselves. Every deadline has three texts in `under`: its name, its subject and its rough date.
    var beside: some View {
        ForEach(0..<row.under.count / 3, id: \.self) { i in
            let name = row.under[i * 3], subject = row.under[i * 3 + 1], rough = row.under[i * 3 + 2], on = Island.first + CGFloat(i) * Island.row + Island.base
            let side = rough.isEmpty ? 0 : min(Ruler.width(rough, Grid.small), (row.width - Grid.hang) * Island.side), x = Grid.hang + Ruler.width(name + ",", Grid.folded) + 5
            if !subject.isEmpty { Words(text: subject, on: on, x: x, width: max(0, row.width - x - (side > 0 ? side + Grid.gap : 0)), tone: .soft).transition(.late) }
            if side > 0 { Words(text: rough, size: Grid.small, on: on, x: row.width - side, width: side + 2, tone: .soft).transition(.late) }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

// Which line lies under a point of the sheet, for what is carried from an island
extension EnvironmentValues { @Entry var under: (CGPoint) -> Place? = { _ in nil } }

// A deadline named a second time, because it can be started. Its line stays on its day, and a click goes there.
struct CopyLine: View {
    @Environment(Store.self) var store; @Environment(\.under) var under; let w: Work, spot: Spot
    @State private var near = false; @State private var hover = false; @State private var carry: CGSize?; @GestureState private var held = false
    var body: some View {
        // On an unfolded day, or without a day, the caret stands before the deadline itself
        let place = store.home(w), chosen = store.cursor == .work(w.id) && place != .undated && !store.isUnfolded(place), awake = hover || chosen, carried = carry != nil
        ZStack(alignment: .topLeading) {
            Color.clear.frame(width: spot.width, height: spot.height).contentShape(Rectangle()).onTapGesture { store.approach(w.id) }.gesture(carrying, isEnabled: !w.done && store.draft.isEmpty)
            // Carried, only its name comes along, as from any other line
            if carried { RoundedRectangle(cornerRadius: 9).fill(Color.page).shadow(color: .black.opacity(0.2), radius: 12, y: 4).frame(width: min(Ruler.width(w.heading, spot.size), spot.words) + 24, height: spot.base + 14).offset(x: -12).allowsHitTesting(false).accessibilityHidden(true) }
            Words(text: w.heading, size: spot.size, on: spot.base, width: spot.words).opacity(w.done ? 0.62 : 1).allowsHitTesting(false)
            Words(text: spot.cells.due, size: Grid.small, on: spot.base, x: spot.width - Ruler.width(spot.cells.due, Grid.small), tone: awake ? .ink : .soft).opacity(carried ? 0 : 1).allowsHitTesting(false)
            Tick(done: w.done, near: near).frame(width: Grid.hang, height: 24, alignment: .leading).contentShape(Rectangle()).onHover { near = $0 }.onTapGesture { store.tick(w) }.help(w.done ? "Put it back (Space)" : "Done (Space)")
                .offset(x: -Grid.hang, y: spot.base - spot.size * Ruler.capital / 2 - 12).opacity(carried ? 0 : 1)
            Capsule().fill(Color.caret).frame(width: 2, height: 18).offset(x: -Grid.hang - 6, y: spot.base - 18 * 0.8).opacity(chosen && !carried ? 1 : 0).allowsHitTesting(false).accessibilityHidden(true)
        }
        .onHover { hover = $0 }.animation(Motion.fade, value: awake).contextMenu { LineMenu(w: w) }
        .accessibilityElement(children: .ignore).accessibilityLabel(store.spoken(w)).accessibilityAddTraits(.isButton).accessibilityAction { store.approach(w.id) }
        .accessibilityActions { Button(w.done ? "Put back" : "Done") { store.tick(w) }; if !w.done { Button("Not today") { store.rest(w) } } }
        // All copies share the turn of their list, so their height decides
        .accessibilitySortPriority(-Double(spot.turn) - Double(spot.y) / 1_000_000).offset(carry ?? .zero).offset(y: carried ? store.drift : 0).offset(x: spot.x, y: spot.y).zIndex(carried ? 1 : 0).transition(.late)
        .onChange(of: held) { if !held, carry != nil { withAnimation(Motion.flow) { carry = nil; if store.carrying == w.id { store.letGo() } } } }
    }
    var carrying: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(Sheet.space)).updating($held) { _, on, _ in on = true }.onChanged { v in
            if carry == nil { withAnimation(Motion.fade) { store.carrying = w.id } }
            withAnimation(.linear(duration: 0.04)) { carry = v.translation }
            store.reach = v.location; store.drift = 0; store.pass(over: under(v.location))
        }.onEnded { _ in withAnimation(Motion.flow) { carry = nil; store.land(w) } }
    }
}
