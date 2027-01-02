import SwiftUI

// The bow of the app, redrawn for the menu bar: wider gaps around the knot, so they stay open at this size
enum MenuIcon {
    static let size = NSSize(width: 21, height: 16)
    // One pink for dark and light wallpapers, at least 3:1 on white and on black
    static let pink = NSColor(srgbRed: 0.941, green: 0.376, blue: 0.624, alpha: 1)
    private static let shape: CGPath = {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        let half = CGMutablePath(), all = CGMutablePath()
        half.move(to: p(400, 356)); half.addCurve(to: p(130, 172), control1: p(330, 266), control2: p(214, 172)); half.addCurve(to: p(40, 400), control1: p(64, 172), control2: p(40, 236))
        half.addCurve(to: p(130, 628), control1: p(40, 564), control2: p(64, 628)); half.addCurve(to: p(400, 454), control1: p(214, 628), control2: p(330, 544)); half.closeSubpath()
        half.move(to: p(424, 546)); half.addCurve(to: p(236, 846), control1: p(392, 660), control2: p(330, 762)); half.addLine(to: p(392, 880))
        half.addCurve(to: p(488, 556), control1: p(452, 800), control2: p(486, 690)); half.addCurve(to: p(424, 546), control1: p(466, 560), control2: p(444, 558)); half.closeSubpath()
        all.addPath(half); all.addPath(half, transform: CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 1024, ty: 0))
        all.addRoundedRect(in: CGRect(x: 450, y: 308, width: 124, height: 192), cornerWidth: 54, cornerHeight: 54); return all
    }()
    static let bow: NSImage = {
        let i = NSImage(size: size, flipped: true) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            let b = shape.boundingBoxOfPath, s = min(r.width / b.width, r.height / b.height)
            c.translateBy(x: r.midX, y: r.midY); c.scaleBy(x: s, y: s); c.translateBy(x: -b.midX, y: -b.midY)
            c.addPath(shape); c.setFillColor(pink.cgColor); c.fillPath(); return true
        }
        i.isTemplate = false; return i
    }()
    static let microphone: NSImage = {
        let look = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium).applying(.init(paletteColors: [pink]))
        let i = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: nil)?.withSymbolConfiguration(look) ?? bow; i.isTemplate = false; return i
    }()
}

extension MenuIcon {
    // The menu bar drops accessibility modifiers, so the words VoiceOver says travel with the picture
    static func named(_ image: NSImage, _ words: String) -> NSImage { let i = image.copy() as! NSImage; i.accessibilityDescription = words; return i }
}

struct MenuBarLabel: View {
    let store: Store
    let reminder: DailyReminder
    let delegate: AppDelegate
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        let listening = store.talk?.stage == .listening, due = Glance(store).due
        HStack(spacing: 3) {
            Image(nsImage: MenuIcon.named(listening ? MenuIcon.microphone : MenuIcon.bow, listening ? "Nursing Baddies is listening" : store.counted(due)))
            if due > 0 { Text("\(due)").monospacedDigit() }
        }.onAppear {
            let open: () -> Void = { openWindow(id: "main"); NSApp.activate() }
            reminder.openMain = open
            delegate.openMain = open
        }
    }
}

// The small planner in the menu bar: the line she writes on, what is late, today, and the days after it
struct GlanceWindow: View {
    @Environment(Store.self) var store; @Environment(\.openWindow) var openWindow; @Bindable private var updates = Updates.shared; @State private var ticked: (toast: UUID, text: String)?
    @FocusState private var at: UUID?
    // Kept outside the window, so an update never restarts over unfinished words
    private var text: String { get { updates.menuDraft } nonmutating set { updates.menuDraft = newValue } }
    static let pen: CGFloat = 22, microphone: CGFloat = 19, width: CGFloat = 400, margin: CGFloat = 20, promised = 3
    var body: some View {
        let new = text.isEmpty ? [] : store.proposed(text), g = Glance(store), order = g.parts.flatMap(\.works).map(\.id)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                TextField("Write what is due", text: $updates.menuDraft, prompt: Text("Write or say what is due").foregroundStyle(Color.soft)).textFieldStyle(.plain).font(.system(size: Self.pen)).tracking(Ruler.tracking(Self.pen)).tint(.caret)
                    .onSubmit { if !new.isEmpty { store.add(new); text = "" } }.onChange(of: text) { if text.contains(where: \.isNewline) { text = text.split(whereSeparator: \.isNewline).joined(separator: " ") } }
                    .onKeyPress(.downArrow) { guard let first = order.first else { return .ignored }; at = first; return .handled }
                // Her words need the large line, so they are heard there
                Microphone(size: Self.microphone) { show(nil); store.beginTalk() }.padding(.trailing, -Microphone.slack(Self.microphone))
            }
            Rectangle().fill(Color.caret).frame(height: 2).padding(.top, 5)
            if !new.isEmpty { promise(new) }
            if g.parts.first?.name == .late { part(g.parts[0], order, first: true) }
            if let today = g.parts.first(where: { $0.name == .today }) { part(today, order, first: g.parts[0] == today) } else {
                head(.today, first: g.parts.first?.name != .late)
                Text(store.quiet(g)).font(.system(size: Grid.small)).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true).padding(.vertical, 4)
            }
            ForEach(g.parts.filter { $0.name != .late && $0.name != .today }, id: \.name) { part($0, order, first: false) }
            Rectangle().fill(Color.hair).frame(height: 1).padding(.top, 14)
            foot(g).font(.system(size: Grid.small)).padding(.top, 12)
        }.foregroundStyle(Color.ink).padding(Self.margin).frame(width: Self.width, alignment: .leading).background(Color.page)
    }
    // What Return will do, before she presses it
    func promise(_ new: [Work]) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(new.prefix(Self.promised).enumerated()), id: \.offset) { i, w in
                Text((i == 0 ? "Return adds " : "and ") + store.preview(w)).fixedSize(horizontal: false, vertical: true)
            }
            if new.count > Self.promised { Text("and \(store.spelled(new.count - Self.promised)) more") }
        }.font(.system(size: Grid.small)).foregroundStyle(Color.soft).padding(.top, 8)
    }
    @ViewBuilder func part(_ p: Glance.Part, _ order: [UUID], first: Bool) -> some View {
        head(p.name, first: first)
        ForEach(p.works) { w in
            GlanceLine(w: w, aside: store.aside(w, in: p.name), chosen: at == w.id, open: { show(w) }, tick: { tick(w) }).focused($at, equals: w.id)
                .onKeyPress(.downArrow) { step(from: w.id, 1, order) }.onKeyPress(.upArrow) { step(from: w.id, -1, order) }
        }
        if p.hidden > 0 { Button("and \(store.spelled(p.hidden)) more") { reveal(p.name) }.buttonStyle(Quiet()).font(.system(size: Grid.small)).padding(.leading, Grid.hang).padding(.vertical, 5).help("Show them in your planner") }
    }
    @ViewBuilder func head(_ n: Glance.Name, first: Bool) -> some View {
        if !first { Rectangle().fill(Color.hair).frame(height: 1).padding(.top, 12) }
        HStack { Text(store.heading(n)).fontWeight(.medium); Spacer(); Text(store.distance(n)).foregroundStyle(Color.soft) }.font(.system(size: Grid.small)).padding(.top, 10).padding(.bottom, 3).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
    @ViewBuilder func foot(_ g: Glance) -> some View {
        HStack(spacing: 0) {
            if let t = store.toast {
                Text(ticked?.toast == t.id ? ticked!.text : t.text).lineLimit(1).truncationMode(.middle)
                if t.undo { Button("Undo") { store.undo() }.buttonStyle(Quiet(strong: true)).padding(.leading, 10).fixedSize() }
                Spacer(minLength: 0)
            } else if !store.batch.isEmpty {
                Button("Look over \(store.batch.count == 1 ? "the new deadline" : "the \(store.spelled(store.batch.count)) new deadlines")") { show(nil) }.buttonStyle(Quiet(strong: true))
            } else {
                Button("Open planner") { show(nil) }.buttonStyle(Quiet()); Spacer()
                if g.rest > 0 { Text("\(store.spelled(g.rest).raised) more").foregroundStyle(Color.soft) }
            }
        }.frame(height: 18)
    }
    func tick(_ w: Work) { withAnimation(Motion.flow) { store.tick(w) }; if let t = store.toast { ticked = (t.id, "\(w.heading) is done") } }
    func step(from id: UUID, _ by: Int, _ order: [UUID]) -> KeyPress.Result {
        guard let i = order.firstIndex(of: id), order.indices.contains(i + by) else { return .ignored }; at = order[i + by]; return .handled
    }
    func show(_ w: Work?) { openWindow(id: "main"); NSApp.activate(); if let w { store.approach(w.id) } }
    // Late work stands under Today in the planner, and Today is open when the page opens
    func reveal(_ n: Glance.Name) {
        show(nil); store.viewing = nil; store.show(.days)
        if case .day(let d) = n { store.unfold(.day(d)) }
    }
}

struct GlanceLine: View {
    static let height: CGFloat = 28
    @Environment(Store.self) var store; let w: Work, aside: String, chosen: Bool, open: () -> Void, tick: () -> Void; @State private var near = false; @State private var hover = false
    var urgent: Bool { w.rank < 2 && !w.done }
    var said: String { [aside, urgent ? store.weight(w).lowercased() : ""].filter { !$0.isEmpty }.joined(separator: ", ") }
    var pill: some View { Text(w.priority).font(.system(size: Grid.small)).foregroundStyle(Tint.high.text.color).padding(.horizontal, 8).frame(height: Columns.pill).background(Tint.high.fill.color, in: .capsule).fixedSize() }
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Button(action: tick) { Tick(done: w.done, near: near).frame(width: Grid.hang, height: Self.height, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain).onHover { near = $0 }.help("Done").accessibilityLabel("Mark \(w.heading) as done")
            Button(action: open) {
                Shared { Text(w.heading).font(.system(size: Grid.folded)).lineLimit(1); HStack(spacing: 10) { if urgent { pill }; Text(aside).font(.system(size: Grid.small)).foregroundStyle(hover ? Color.ink : .soft).lineLimit(1) } }.contentShape(Rectangle())
            }.buttonStyle(.plain).help("\(w.heading)\n\(said)").accessibilityLabel("\(w.heading), \(said)").accessibilityHint("Opens it in your planner")
        }.onHover { hover = $0 }.animation(Motion.fade, value: hover)
            .background { if chosen { RoundedRectangle(cornerRadius: 6).strokeBorder(Color.ink, lineWidth: 1.5).padding(.horizontal, -7) } }
            .focusable().focusEffectDisabled().onKeyPress(.return) { open(); return .handled }.onKeyPress(.space) { tick(); return .handled }
            .contextMenu { Changes(w: w) }
            // The calendar hangs from the line in the planner, so choosing a day there needs the large window
            .onChange(of: store.dating) { if store.dating == w.id, NSApp.keyWindow?.identifier?.rawValue != "main" { open() } }
    }
    // A title and its soft words at the right end, or under it when both do not fit on one row, so neither is cut for the other
    struct Shared: Layout {
        static let gap: CGFloat = 12, air: CGFloat = 4, between: CGFloat = 1
        private func sizes(_ s: Subviews, _ room: CGFloat?) -> (title: CGSize, aside: CGSize, stacked: Bool) {
            let all = s.map { $0.sizeThatFits(.unspecified) }; return (all[0], all[1], room.map { all[0].width + Self.gap + all[1].width > $0 } ?? false)
        }
        func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize {
            let n = sizes(s, p.width), one = n.title.width + Self.gap + n.aside.width
            return CGSize(width: p.width ?? one, height: n.stacked ? n.title.height + Self.between + n.aside.height + 2 * Self.air : GlanceLine.height)
        }
        func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews s: Subviews, cache: inout ()) {
            let n = sizes(s, r.width), room = ProposedViewSize(width: r.width, height: nil)
            if n.stacked {
                s[0].place(at: CGPoint(x: r.minX, y: r.minY + Self.air), anchor: .topLeading, proposal: room); s[1].place(at: CGPoint(x: r.minX, y: r.maxY - Self.air), anchor: .bottomLeading, proposal: room)
            } else {
                s[0].place(at: CGPoint(x: r.minX, y: r.midY), anchor: .leading, proposal: .unspecified); s[1].place(at: CGPoint(x: r.maxX, y: r.midY), anchor: .trailing, proposal: .unspecified)
            }
        }
    }
}
