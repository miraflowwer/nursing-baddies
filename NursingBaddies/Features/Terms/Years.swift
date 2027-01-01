import SwiftUI

// The years beside each other in equal places. The shown one is in ink, over a rule that moves to the next.
struct YearsRow: View {
    @Environment(Store.self) var store; let row: Row, grid: Grid
    var body: some View {
        let at = row.under.firstIndex(of: row.name) ?? 0, place = (grid.right - grid.left) / CGFloat(max(row.under.count, 1))
        ZStack(alignment: .topLeading) {
            ForEach(Array(row.under.enumerated()), id: \.element) { i, name in
                Button { store.showYear(i + 1) } label: { Text(name).font(.system(size: Grid.head)).tracking(Ruler.tracking(Grid.head)).lineLimit(1).frame(width: place - Grid.gap, alignment: .leading) }
                    .buttonStyle(Quiet(current: i == at))
                    .help(i == at - 1 ? "\(name) (\u{2318}[)" : i == at + 1 ? "\(name) (\u{2318}])" : name)
                    .accessibilityLabel(name).accessibilityValue(store.latest(in: i + 1) == nil ? "Not started" : "").accessibilityAddTraits(i == at ? .isSelected : [])
                    .offset(x: CGFloat(i) * place, y: Ruler.top(Grid.head, on: row.base))
            }
            Rectangle().fill(Color.ink).frame(width: Ruler.width(row.name, Grid.head), height: 2).offset(x: CGFloat(at) * place, y: row.base + Compositor.ruled).allowsHitTesting(false).accessibilityHidden(true)
        }
        .offset(x: grid.left, y: row.y).accessibilityElement(children: .contain).accessibilityLabel("Years").accessibilitySortPriority(-Double(row.turn))
    }
}

// The lines of one year leave to one side while those of the other come in from the opposite one.
// The way is read when a line comes or goes, because a line that leaves is no longer told anything new.
struct Sliding: Transition {
    static let far: CGFloat = 140
    func body(content: Content, phase: TransitionPhase) -> some View { content.offset(x: phase.isIdentity ? 0 : -phase.value * Turning.way * Sliding.far) }
}
extension AnyTransition { @MainActor static var turning: AnyTransition { .late.combined(with: AnyTransition(Sliding())) } }
