import SwiftUI

// The top of the window. In its corner stand the two ways to list the work, what just happened, or what Return will do. Under that is the largest thing here,
// the line she writes on or speaks to, and the pink rule from which the sheet hangs.
struct Header: View {
    @Environment(Store.self) var store; let grid: Grid, stops: [Stop]; @Binding var lift: CGFloat
    var body: some View {
        let room = grid.right - grid.left - Microphone.room
        ZStack(alignment: .topLeading) {
            // Solid, because the sheet scrolls underneath it, and still a place to hold the window by
            Color.page.frame(height: grid.top).gesture(WindowDragGesture()).accessibilityHidden(true)
            corner.frame(width: grid.right - max(grid.left, Grid.lights), height: Grid.bar, alignment: .trailing).offset(x: max(grid.left, Grid.lights))
            ZStack(alignment: .topLeading) {
                if let hint { Text(hint).font(.system(size: grid.pen)).tracking(Ruler.tracking(grid.pen)).foregroundStyle(Color.soft).lineLimit(1).frame(width: room, alignment: .leading).padding(.leading, 6).id(hint).transition(.late).allowsHitTesting(false).accessibilityHidden(true) }
                Writing(size: grid.pen, stops: stops).frame(width: room).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
                    let more = max(0, h - (grid.pen * Ruler.natural).rounded(.up) - 6); if abs(more - lift) > 1 { withAnimation(Motion.flow) { lift = more } }
                }
                if let talk = store.talk, store.draft.isEmpty { Said(words: talk.words, size: grid.pen, width: room).transition(.late) }
            }.offset(x: grid.left, y: Ruler.top(grid.pen, on: grid.line))
            Microphone().offset(x: grid.right - Microphone.hit(Microphone.size) + Microphone.slack(Microphone.size), y: grid.line - grid.pen * Ruler.capital / 2 - Microphone.hit(Microphone.size) / 2)
            Voice(sound: store.ears?.sound, on: store.talk?.stage == .listening, width: grid.right - grid.left).offset(x: grid.left, y: grid.top + 1 - Voice.high)
        }.frame(width: grid.width, height: grid.top + 2, alignment: .topLeading)
    }
    // What the empty line asks for
    private var hint: String? {
        guard store.draft.isEmpty else { return nil }
        if let talk = store.talk, talk.stage != .opening { return talk.stage == .listening && talk.words.isEmpty ? "Say it all, in any order" : nil }
        return store.batch.isEmpty ? "Write or say what is due" : "Write or say what is missing"
    }
    @ViewBuilder private var corner: some View {
        // While she writes, speaks or carries something, only what comes of it matters. A list that waits leaves both pages in reach.
        let busy = !store.draft.isEmpty || store.talk != nil || store.carrying != nil
        if busy, let promise = store.promise { says(promise) }
        else {
            HStack(alignment: .firstTextBaseline, spacing: 24) {
                if store.toast == nil, let promise = store.promise { says(promise) }
                if let t = store.toast {
                    HStack(spacing: 12) { Text(t.text).foregroundStyle(Color.soft).lineLimit(1).truncationMode(.middle); if t.undo { Button("Undo") { store.undo() }.buttonStyle(Quiet(strong: true)).help("Undo (\u{2318}Z)") } }.font(.system(size: Grid.small)).id(t.id).transition(.handover)
                }
                let updates = Updates.shared
                if updates.available {
                    Button(updates.label) { updates.install() }
                        .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.small)
                        .monospacedDigit().disabled(!updates.safe)
                        .help(updates.safe ? "Download the update and restart" : "Finish editing to update")
                } else if let status = updates.status {
                    says(status)
                }
                ForEach(Page.allCases, id: \.self) { p in
                    Button(p.rawValue) { store.show(p) }.buttonStyle(Quiet(current: store.page == p)).font(.system(size: Grid.text)).fixedSize().help("\(p.rawValue) (\u{2318}\(p.key))").accessibilityAddTraits(store.page == p ? .isSelected : [])
                }
            }.transition(.handover)
        }
    }
    private func says(_ promise: String) -> some View { Text(promise).font(.system(size: Grid.small)).foregroundStyle(Color.soft).monospacedDigit().lineLimit(1).id(store.fetching == nil ? promise : "fetching").transition(.handover) }
}

// At the end of a line, as large as the words on it. While it listens it is filled and pink.
struct Microphone: View {
    static let size: CGFloat = 27, room: CGFloat = 60
    // The square that takes the click, and what of it is empty beside the drawing, so that the drawing can stand exactly at the end of a rule
    static func hit(_ size: CGFloat) -> CGFloat { size + 17 }
    static func slack(_ size: CGFloat) -> CGFloat { (hit(size) - size * 0.74) / 2 }
    @Environment(Store.self) var store; var size = Microphone.size, begin: (() -> Void)?; @State private var hover = false
    var body: some View {
        let on = store.talk.map { $0.stage != .ending } ?? false, hears = store.talk?.stage == .listening
        Button { if on { store.endTalk() } else if let begin { begin() } else { store.beginTalk() } } label: {
            // Two static symbols crossfaded avoid the symbol-transition graphics spike on macOS 26.
            ZStack {
                Image(systemName: "mic").opacity(hears ? 0 : 1)
                Image(systemName: "mic.fill").opacity(hears ? 1 : 0)
            }.accessibilityHidden(true).font(.system(size: size, weight: .light)).foregroundStyle(hears || hover && !on ? Color.caret : on ? .soft : .ink).frame(width: Microphone.hit(size), height: Microphone.hit(size)).contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { hover = $0 }.animation(Motion.fade, value: hover).animation(Motion.fade, value: on).animation(Motion.fade, value: hears)
            .help(hears ? "Done speaking (Return)" : on ? "Getting ready to listen. A click stops it." : "Say what is due (\u{2318}L)").accessibilityLabel(on ? "Stop listening" : "Say what is due").accessibilityValue(hears ? "Listening" : on ? "Getting ready" : "Stopped")
    }
}

// Her words, spelled the way they were understood. They grow to the right, and once the line is full they move on to the left.
struct Said: View {
    let words: String, size: CGFloat, width: CGFloat; @State private var shown = 0
    // The Mac answers about once a second. What came new with an answer appears word by word in this time.
    static let spread = 0.4
    // Only the end can be seen, so what is far behind it is measured in steps and no longer drawn
    static let step = 10, drawn = 24, dim: CGFloat = 56
    var body: some View {
        let every = words.trimmingCharacters(in: CharacterSet(charactersIn: " .,!?;:")).split(separator: " "), all = Array(every.prefix(Motion.still ? every.count : shown)), cut = max(0, (all.count - Said.drawn) / Said.step * Said.step)
        let before = stride(from: 0, to: cut, by: Said.step).reduce(CGFloat(0)) { $0 + Ruler.width(all[$1..<($1 + Said.step)].joined(separator: " ") + " ", size) }, tail = all[cut...].joined(separator: " ")
        let over = min(0, width - before - Ruler.width(tail, size) - 2)
        Text(tail).font(.system(size: size)).tracking(Ruler.tracking(size)).foregroundStyle(Color.ink).lineLimit(1).fixedSize().offset(x: before).transaction { $0.animation = nil }
            .offset(x: over).animation(Motion.slide, value: over).frame(width: width, alignment: .leading)
            .mask(alignment: .leading) { HStack(spacing: 0) { LinearGradient(colors: [.black.opacity(over < 0 ? 0 : 1), .black], startPoint: .leading, endPoint: .trailing).frame(width: Said.dim); Color.black }.frame(height: size * 2) }
            .task(id: words) { let from = min(shown, every.count), new = every.count - from; shown = from; while shown < every.count, !Task.isCancelled { shown += 1; try? await Task.sleep(for: .seconds(Said.spread / Double(new))) } }
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

// The rule under the line. Her voice enters it at the microphone and runs along it to the left, so she sees that she is heard.
struct Voice: View {
    static let high: CGFloat = 9, pace: CGFloat = 170
    let sound: Sound?, on: Bool, width: CGFloat; @State private var moving = false
    var body: some View {
        TimelineView(.animation(paused: !moving)) { t in
            let now = moving ? sound?.recent : nil
            Wave(levels: now?.levels ?? [], ago: now?.ago ?? 0, time: t.date.timeIntervalSinceReferenceDate, strength: on && !Motion.still ? 1 : 0).stroke(Color.caret, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
        }
        .frame(width: width, height: Voice.high * 2).animation(.smooth(duration: 0.8), value: on).allowsHitTesting(false).accessibilityHidden(true)
        .task(id: on) { if on { moving = !Motion.still } else { try? await Task.sleep(for: .seconds(1)); if !Task.isCancelled { moving = false } } }
    }
}
struct Wave: Shape {
    let levels: [Float], ago: Double, time: Double; var strength: CGFloat
    var animatableData: CGFloat { get { strength } set { strength = newValue } }
    // How long before the newest sound the rule begins, so there is always a sound after the one that is drawn
    private static let late = 0.16
    private func level(_ seconds: Double) -> CGFloat {
        let i = (seconds + Wave.late - ago) / Sound.beat, k = Int(i.rounded(.down)), f = i - Double(k); func at(_ n: Int) -> Double { let j = levels.count - 1 - max(n, 0); return j >= 0 && j < levels.count ? Double(levels[j]) : 0 }
        let s = f * f * (3 - 2 * f); return CGFloat(at(k) * (1 - s) + at(k + 1) * s)
    }
    func path(in r: CGRect) -> Path {
        guard strength > 0.001, !levels.isEmpty else { return Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.width, y: r.midY)) } }
        return Path { p in
            for x in stride(from: CGFloat(0), through: r.width, by: 3) {
                // The way the sound has come so far. It rises behind the microphone and dies down on the way.
                let way = r.width - x, turn = Double(way) - time * Double(Voice.pace), rise = min(way / 70, 1), fall = pow(max(0, 1 - way / r.width), 0.7)
                let swing = 0.7 * sin(turn / 112 * 2 * .pi) + 0.3 * sin(turn / 47 * 2 * .pi + 1), y = r.midY + Voice.high * 0.9 * strength * rise * fall * level(Double(way / Voice.pace)) * CGFloat(swing)
                x == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
            }
        }
    }
}
