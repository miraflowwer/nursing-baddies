import SwiftUI

// The totals above a table, as her sheet had them: bars for types and priorities, a ring for the status. Each of them is a filter.
struct SummaryRow: View {
    @Environment(Store.self) var store; let row: Row, grid: Grid
    // The widest bar, and the words before the bars of types and of priorities
    static let bar: CGFloat = 105, type: CGFloat = 84, weight: CGFloat = 70, count: CGFloat = 30
    var body: some View {
        let t = store.totals, now = store.sifting, wide = grid.right - grid.left, second = (wide * 0.205).rounded(), third = (wide * 0.42).rounded(), last = (wide * 0.64).rounded()
        ZStack(alignment: .topLeading) {
            TotalsWords(totals: t, home: row.id != .totals, width: second - Grid.gap)
            if t.whole > 0 {
                bars(t.types, now, SummaryRow.type, third - second - Grid.gap).offset(x: second)
                bars(t.priorities, now, SummaryRow.weight, last - third - Grid.gap).offset(x: third)
                HStack(spacing: 20) {
                    Ring(counts: t.statuses, now: now) { store.sift($0) }.frame(width: Summary.ring, height: Summary.ring)
                    VStack(alignment: .leading, spacing: 4) { ForEach(t.statuses) { c in CountButton(count: c, now: now) { HStack(spacing: 8) { Circle().fill(Tint.bar(c.sieve)).frame(width: 10, height: 10); Text(c.sieve.title); number(c.n) } } } }
                }.offset(x: last)
            }
        }
        .font(.system(size: Grid.small)).frame(width: wide, height: row.height - Summary.around * 2, alignment: .topLeading).offset(x: grid.left, y: row.y + Summary.around)
        .accessibilityElement(children: .contain).accessibilityLabel("Totals").accessibilitySortPriority(-Double(row.turn))
    }
    private func bars(_ all: [Totals.Count], _ now: Sieve?, _ name: CGFloat, _ room: CGFloat) -> some View {
        let most = CGFloat(all.map(\.n).max() ?? 1), unit = min(15, min(SummaryRow.bar, room - name - SummaryRow.count) / most)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(all) { c in
                CountButton(count: c, now: now) {
                    HStack(spacing: 0) {
                        Text(c.sieve.title).lineLimit(1).frame(width: name, alignment: .leading)
                        UnevenRoundedRectangle(bottomTrailingRadius: 3, topTrailingRadius: 3).fill(Tint.bar(c.sieve)).frame(width: max(2, CGFloat(c.n) * unit), height: 11)
                        number(c.n).padding(.leading, 8)
                    }.frame(width: room, height: Summary.row, alignment: .leading)
                }
            }
        }
    }
    private func number(_ n: Int) -> some View { Text("\(n)").monospacedDigit().foregroundStyle(Color.soft).contentTransition(.numericText()) }
}

// A count that filters. While another one does, it steps back.
struct CountButton<Label: View>: View {
    @Environment(Store.self) var store; let count: Totals.Count, now: Sieve?; @ViewBuilder let label: Label; @State private var hover = false
    var body: some View {
        let on = now == count.sieve
        Button { store.sift(count.sieve) } label: { label.contentShape(Rectangle()) }.buttonStyle(.plain).underline(on || hover, color: on ? .ink : .line).opacity(now == nil || on || hover ? 1 : 0.4).onHover { hover = $0 }
            .animation(Motion.fade, value: hover).animation(Motion.fade, value: now).help(on ? "Show all" : "Show only \(count.sieve.words)")
            .accessibilityLabel("\(count.sieve.words.raised), \(count.n)").accessibilityHint(on ? "Shows all again" : "Shows only these").accessibilityAddTraits(on ? .isSelected : [])
    }
}

// How many are left, where they pile up, and which semester this is
struct TotalsWords: View {
    @Environment(Store.self) var store; let totals: Totals, home: Bool, width: CGFloat
    var body: some View {
        let now = store.sifting
        VStack(alignment: .leading, spacing: 4) {
            Text(store.spoken(totals)).font(.system(size: totals.whole == 0 ? Grid.head : Grid.total)).tracking(Ruler.tracking(Grid.total)).contentTransition(.numericText()).lineLimit(2).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            if let now { ShowAll(words: "Only \(now.words)") }
            else if !totals.says.isEmpty { Text(totals.says).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true) }
            if home {
                Menu { ForEach(store.shelves.reversed()) { t in Toggle(t.name, isOn: Binding(get: { t.id == store.semester }, set: { _ in store.visit(t.id) })) } } label: { Phrase(text: Term.name(store.semester)) }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().help("Show another semester").accessibilityLabel("Semester: \(Term.name(store.semester))")
                // A semester without work can go again
                if !store.holds(store.semester), store.terms.count > 1 { Button("Remove this semester") { store.end(store.semester) }.buttonStyle(Quiet()) }
            }
        }.frame(width: width, alignment: .leading)
    }
}
struct ShowAll: View {
    @Environment(Store.self) var store; let words: String
    var body: some View { HStack(spacing: 10) { Text(words).foregroundStyle(Color.soft).lineLimit(1); Button("Show all") { store.sift(nil) }.buttonStyle(Quiet(strong: true)).fixedSize().help("Show all (Escape)") } }
}

// The status of everything to do, as parts of a ring
struct Ring: View {
    let counts: [Totals.Count], now: Sieve?, pick: (Sieve) -> Void
    var body: some View {
        let whole = Double(max(counts.reduce(0) { $0 + $1.n }, 1)); var from = 0.0
        let parts = counts.map { c in let a = from; from += Double(c.n) / whole; return (c, a, from) }
        ZStack { ForEach(parts, id: \.0.id) { c, a, b in
            let part = Part(from: a, to: b, gap: counts.count > 1 ? 1.5 : 0)
            part.fill(Tint.bar(c.sieve)).opacity(now == nil || now == c.sieve ? 1 : 0.35).contentShape(part).onTapGesture { pick(c.sieve) }.help("Show only \(c.sieve.words)")
        } }.animation(Motion.fade, value: now).accessibilityHidden(true)
    }
    struct Part: Shape {
        var from: Double, to: Double; let gap: CGFloat
        var animatableData: AnimatablePair<Double, Double> { get { .init(from, to) } set { from = newValue.first; to = newValue.second } }
        func path(in r: CGRect) -> Path {
            let c = CGPoint(x: r.midX, y: r.midY), out = min(r.width, r.height) / 2, hole = out * 0.52
            func at(_ x: Double) -> Angle { .degrees(x * 360 - 90) }; func half(_ radius: CGFloat) -> Angle { .radians(Double(gap / 2 / radius)) }
            return Path { p in
                p.addArc(center: c, radius: out, startAngle: at(from) + half(out), endAngle: at(to) - half(out), clockwise: false)
                p.addArc(center: c, radius: hole, startAngle: at(to) - half(hole), endAngle: at(from) + half(hole), clockwise: true); p.closeSubpath()
            }
        }
    }
}

// The totals in one line: what Week and Month have room for, and what stays once a table is scrolled
struct TotalsLine: View {
    @Environment(Store.self) var store
    static let named: Set<String> = ["Very High", "High", "In Progress"]
    var body: some View {
        let t = store.totals
        HStack(alignment: .firstTextBaseline, spacing: 20) {
            if let now = store.sifting, let n = (t.types + t.priorities + t.statuses).first(where: { $0.sieve == now })?.n { ShowAll(words: "Showing \(n) of \(t.whole), only \(now.words)") }
            else {
                Text(store.spoken(t)).foregroundStyle(Color.ink)
                ForEach((t.priorities + t.statuses).filter { TotalsLine.named.contains($0.sieve.name) }) { c in Button("\(c.n) \(c.sieve.words)") { store.sift(c.sieve) }.buttonStyle(Quiet()).help("Show only \(c.sieve.words)") }
            }
        }.font(.system(size: Grid.small)).lineLimit(1).fixedSize()
    }
}
struct LineRow: View {
    let row: Row, grid: Grid
    var body: some View { TotalsLine().frame(height: row.height).offset(x: grid.left, y: row.y).accessibilityElement(children: .contain).accessibilityLabel("Totals").accessibilitySortPriority(-Double(row.turn)) }
}

// The names of the columns
struct Headings: View {
    let grid: Grid, kind: Columns.Kind
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.headings.frame(width: grid.width, height: Columns.headings)
            Rectangle().fill(Color.hair).frame(width: grid.width, height: 1).offset(y: Columns.headings - 1)
            ForEach(grid.columns(kind).names, id: \.0) { n, s in Words(text: n, size: Grid.small, on: 18, x: s.x, width: s.width, tone: .soft) }
        }.allowsHitTesting(false).accessibilityHidden(true)
            // The sheet says of each row whether it can be read, which would undo this without an element around it
            .accessibilityElement(children: .contain)
    }
}

// What stays under the header while a table scrolls: its totals in one line, and the names of its columns
struct Pinned: View {
    static let high = Columns.line + Columns.headings
    let plan: Plan, grid: Grid, scrolled: ScrollBox, read: Bool
    var body: some View {
        // At this point the names of the columns on the page stand exactly where these do
        if let h = plan.row(.headings), case let past = scrolled.seen - (h.y - grid.top - Columns.line), past > -24 {
            let on = past >= 0
            ZStack(alignment: .topLeading) {
                Color.page.frame(width: grid.width, height: Columns.line).opacity(min(max((past + 24) / 24, 0), 1))
                TotalsLine().frame(height: Columns.line).offset(x: grid.left).opacity(min(max((past + 12) / 12, 0), 1)).allowsHitTesting(on)
                if on { Headings(grid: grid, kind: h.kind).offset(y: Columns.line) }
            }.frame(width: grid.width, height: Pinned.high, alignment: .topLeading).offset(y: grid.top).allowsHitTesting(on).accessibilityHidden(!on || !read)
        }
    }
}
