import SwiftUI

// Beside a new deadline: takes it off the list. It also strikes the title of one that is to be deleted.
struct RemoveWord: View {
    @Environment(Store.self) var store; let w: Work, spot: Spot, grid: Grid
    // Beside "will be deleted" the word Remove would say the opposite of what it does
    static func word(_ w: Work, _ s: Store) -> String { s.erased.contains(w.id) ? "Keep it" : "Remove" }
    var body: some View {
        let word = RemoveWord.word(w, store), end = spot.ending(word, grid), awake = spot.form != .open && (store.hover == .work(w.id) || store.pointed == .work(w.id))
        if store.erased.contains(w.id) {
            Words(text: w.heading, size: spot.size, on: spot.base, width: spot.words, rows: spot.rows, tone: .clear).strikethrough(true, color: .ink).allowsHitTesting(false).accessibilityHidden(true).transition(.late)
        }
        Button(word) { store.leaveOut(w) }.buttonStyle(Quiet(strong: true)).font(.system(size: Grid.small)).fixedSize().help(store.talk == nil ? "\(word) (Space)" : word).accessibilityLabel("\(word): \(w.heading)")
            .frame(width: spot.width, alignment: .trailing).offset(y: Ruler.top(Grid.small, on: spot.base + CGFloat(end.row) * Grid.step))
            .animation(Motion.fade) { $0.opacity(awake ? 1 : 0) }.allowsHitTesting(awake).accessibilityHidden(!awake)
    }
}

// What was understood last or has to be asked, and once she has stopped, what can be done with the whole list
struct FrontWords: View {
    @Environment(Store.self) var store; let row: Row, grid: Grid; @Environment(\.appearsActive) private var active
    var body: some View {
        let wide = grid.right - grid.title, asks = !store.question.isEmpty, room = wide - (asks ? 0 : Store.undoing)
        ZStack(alignment: .topLeading) {
            if !row.says.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(row.says).lineSpacing(Grid.note - Grid.small * Ruler.natural).lineLimit(Compositor.told).foregroundStyle(asks ? Color.ink : .soft).frame(width: min(Ruler.width(row.says, Grid.small) + 2, room), alignment: .leading).fixedSize(horizontal: false, vertical: true)
                    // It takes back what she said, never older work in the planner
                    if !asks, store.canUndoSaid { Button("Undo") { _ = store.unsay() }.buttonStyle(Quiet(strong: true)).fixedSize().help("Undo the last spoken order") }
                }.font(.system(size: Grid.small)).id(row.says).transition(.handover).offset(y: Ruler.top(Grid.small, on: row.saysAt))
            }
            if !row.subject.isEmpty {
                HStack(spacing: 12) {
                    // Behind another app the system takes the color out of the button, so its words turn dark
                    Button { store.addAll() } label: { Text(row.subject).foregroundStyle(active ? Color.page : .ink) }.buttonStyle(.borderedProminent).tint(.ink).help("\(row.subject) (Return)")
                    Button { store.leaveAllOut() } label: { Text(row.due).foregroundStyle(Color.ink) }.buttonStyle(.bordered).keyboardShortcut(.delete, modifiers: [.command, .shift]).help("\(row.due) (\u{21E7}\u{2318}\u{232B})")
                }.font(.system(size: Grid.small)).fixedSize().frame(height: Store.buttons).offset(y: row.restAt).transition(.late)
                if !row.rest.isEmpty { Words(text: row.rest, size: Grid.small, on: row.restAt + Store.buttons + 20, tone: .soft).transition(.late) }
            }
        }.offset(x: grid.title - grid.left)
    }
}

// The front sheet ends here. Behind its edge lies the planner, a little darker.
struct Edge: View {
    let at: CGFloat, width: CGFloat, height: CGFloat
    var body: some View {
        Group {
            Color.back.frame(width: width, height: max(0, height - at)).offset(y: at)
            Rectangle().fill(Color.line).frame(width: width, height: 1).offset(y: at)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

// Lies over the planner instead of fading its lines, so these take a click at once. The shadow of the front sheet falls on it.
struct Veil: View {
    static let fall: CGFloat = 64
    @Environment(Store.self) var store; let plan: Plan, at: CGFloat, width: CGFloat, height: CGFloat, pointer: Pointer
    var body: some View {
        let clear = pointer.past || store.looksBehind(plan), seen = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? Store.dimmedLess : Store.dimmed
        Group {
            Color.back.frame(width: width, height: max(0, height - at - 1)).offset(y: at + 1).animation(Motion.fade) { $0.opacity(clear ? 0 : 1 - seen) }
            // A short falloff avoids a full-sheet shadow bitmap during the transition.
            LinearGradient(colors: [.black.opacity(0.04), .black.opacity(0.013), .black.opacity(0.002), .clear, .clear], startPoint: .top, endPoint: .bottom)
                .frame(width: width, height: Veil.fall).offset(y: at + 1)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
// Whether the pointer is over the planner. Only the veil follows it, so nothing else is drawn again when it crosses the edge.
@Observable final class Pointer { var past = false }
