import SwiftUI

// A week with its seven days, or the name of the month above them. The titles are deadlines, drawn over it by the sheet.
struct WeekRow: View {
    @Environment(Store.self) var store; let row: Row, grid: Grid, plan: Plan
    var body: some View {
        let byDay: [Date: [Work]] = row.id == .span ? [:] : Dictionary(grouping: store.written.filter { $0.due != nil }, by: { $0.due! })
        let spanName = plan.row(.span)?.name
        ZStack(alignment: .topLeading) {
            if row.id == .span { span } else if case .week(let first) = row.id { ForEach(Array(Weeks.days(first).enumerated()), id: \.element) { i, d in day(i, d, byDay: byDay, spanName: spanName).offset(x: CGFloat(i) * Weeks.column(grid)) } }
        }
        .frame(width: grid.right - grid.left, height: row.height, alignment: .topLeading).offset(x: grid.left, y: row.y)
        .accessibilityElement(children: .contain).accessibilitySortPriority(-Double(row.turn))
    }

    @ViewBuilder var span: some View {
        let kind = store.page == .week ? "week" : "month"
        Words(text: row.name, size: Grid.head, on: row.base, change: .opacity).allowsHitTesting(false).accessibilityAddTraits(.isHeader)
        HStack(spacing: 24) {
            ForEach(Array(row.under.enumerated()), id: \.offset) { i, s in Button(s) { store.turnSpan(i == 1) }.buttonStyle(Quiet()).accessibilityLabel("\(i == 0 ? "Previous" : "Next") \(kind), \(s)") }
        }.font(.system(size: Grid.text)).fixedSize().frame(width: grid.right - grid.left, alignment: .trailing).offset(y: Ruler.top(Grid.text, on: row.base))
        ForEach(0..<7, id: \.self) { i in Words(text: Weeks.days(Weeks.start(store.today))[i].says("EEE"), size: Grid.small, on: row.restAt, x: CGFloat(i) * Weeks.column(grid), tone: .soft) }.allowsHitTesting(false).accessibilityHidden(true)
    }

    func day(_ i: Int, _ d: Date, byDay: [Date: [Work]], spanName: String?) -> some View {
        let place = Place.day(d), slim = row.quiet, wide = Weeks.column(grid), size = slim ? Grid.text : Grid.date, number = d.says("d"), long = Ruler.width(number, size)
        let chosen = store.cursor == .line(place), awake = chosen || store.hover == .line(place) || slim && store.cursor == .line(row.id)
        let taking = store.landing == place || row.due == d.says(Work.stamp), today = d == store.today, inside = d.says("MMMM yyyy") == spanName
        let dayWorks = byDay[d] ?? []
        let busy = slim && !dayWorks.isEmpty
        let spoken: String = {
            let sorted = dayWorks.sorted(by: Store.sooner), dayName = d.says("EEEE, MMMM d")
            return sorted.isEmpty ? "\(dayName), nothing due" : "\(dayName), \(store.spelled(sorted.count)) \(sorted.count == 1 ? "deadline" : "deadlines"): \(sorted.map { $0.heading + (store.isLate($0) ? ", late" : "") }.joined(separator: ", "))"
        }()
        return ZStack(alignment: .topLeading) {
            Color.clear.frame(width: wide, height: row.height).contentShape(Rectangle()).onTapGesture { store.choose(d, slim: slim) }
                .accessibilityElement().accessibilityLabel(spoken).accessibilityAddTraits(.isButton).accessibilityAction { store.choose(d, slim: slim) }
            Group {
                Rectangle().fill(awake ? Color.line : .hair).frame(width: wide, height: 1).animation(Motion.fade, value: awake)
                Words(text: number, size: size, on: row.base, tone: awake || taking || today || inside && !slim ? .ink : .soft).monospacedDigit().animation(Motion.fade, value: awake)
                Rectangle().fill(Color.soft).frame(width: long, height: 1).offset(y: row.base + 3).opacity(busy && !today && !taking ? 1 : 0)
                Rectangle().fill(taking ? Color.caret : .ink).frame(width: long, height: 2).offset(y: row.base + 3).opacity(taking || today ? 1 : 0).animation(Motion.fade, value: taking)
                // A day inside a week has no line of its own for the caret of the sheet to stand before
                Capsule().fill(Color.caret).frame(width: 2, height: 18).offset(x: -6, y: row.base - 14.4).opacity(chosen && plan.row(place) == nil ? 1 : 0)
                if !slim { words(i, place) }
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    // How many more there are, and the titles of a day that is open below
    @ViewBuilder func words(_ i: Int, _ place: Place) -> some View {
        let room = Weeks.room(grid), large = store.page == .week
        let works = (row.under.indices.contains(i) ? row.under[i] : "").split(separator: " ").compactMap { store.work(UUID(uuidString: String($0))) }, tops = works.reduce(into: [Weeks.head]) { $0.append($0.last! + store.piece($1, room, large: large).height) }
        if row.more.indices.contains(i), !row.more[i].isEmpty {
            let end = works.isEmpty ? plan.end(of: place).map { $0 - row.y } ?? Weeks.head : tops.last!
            Words(text: row.more[i], size: Grid.small, on: end + 14, width: room, tone: .soft).transition(.late)
        }
        if !works.isEmpty {
            ForEach(Array(works.enumerated()), id: \.element.id) { n, w in
                let p = store.piece(w, room, large: large)
                Words(text: large ? w.heading : store.brief(w, room), size: large ? Grid.folded : Grid.small, on: tops[n] + p.base, width: room, rows: p.rows, leading: Grid.step, tone: .soft)
            }.transition(.late)
        }
    }
}
