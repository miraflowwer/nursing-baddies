import SwiftUI

// Type on the way to its size. It is set once, in the size it is going to, and only scaled on the way there,
// with an effect the system can draw without asking the app again.
struct Growing: GeometryEffect {
    var size: CGFloat; let type: CGFloat; init(_ s: CGFloat) { size = s; type = s }
    var animatableData: CGFloat { get { size } set { size = newValue } }
    func effectValue(size _: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(scaleX: size / type, y: size / type)) }
}

// Words standing on a baseline. A size or width they are going to holds from the start, so they never wrap twice on the way.
struct Words: View {
    let text: String; var size = Grid.text; let on: CGFloat; var x: CGFloat = 0, width: CGFloat?, rows = 1, leading = Grid.leading, tone = Color.ink, change = ContentTransition.identity
    var body: some View {
        Text(text).font(.system(size: size)).tracking(Ruler.tracking(size)).lineSpacing(max(0, leading - size * Ruler.natural)).lineLimit(rows).truncationMode(.tail).multilineTextAlignment(.leading)
            .contentTransition(change).frame(width: width, alignment: .topLeading).fixedSize(horizontal: width == nil, vertical: true)
            .transaction(value: [size, width ?? 0, CGFloat(rows)]) { $0.animation = nil }
            .modifier(Growing(size)).foregroundStyle(tone).offset(x: x, y: Ruler.top(size, on: on))
    }
}

// The circle in front of a deadline. The tick draws itself; under the pointer it shows faintly what a click will do.
struct Tick: View {
    static let size: CGFloat = 18
    let done: Bool, near: Bool; var fresh = false
    var body: some View {
        ZStack {
            Circle().strokeBorder(fresh ? Color.caret : near ? .ink : .soft, lineWidth: 1.3).opacity(done ? 0 : 1)
            Circle().fill(Color.ink).scaleEffect(done ? 1 : 0.5).opacity(done ? 1 : 0)
            Check().trim(from: 0, to: done || near && !fresh ? 1 : 0).stroke(done ? Color.page : .soft, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)).opacity(done || near ? 1 : 0)
            if fresh { Capsule().fill(Color.caret).frame(width: 8, height: 1.4).opacity(near ? 1 : 0) }
        }.frame(width: Tick.size, height: Tick.size).animation(Motion.tick, value: done).animation(Motion.fade, value: near)
    }
    struct Check: Shape {
        func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: r.width * 0.29, y: r.height * 0.53)); p.addLine(to: CGPoint(x: r.width * 0.44, y: r.height * 0.67)); p.addLine(to: CGPoint(x: r.width * 0.71, y: r.height * 0.35)) } }
    }
}

// What leaves goes first and what arrives comes last, so the two are never read through each other
extension AnyTransition { static var late: AnyTransition { .asymmetric(insertion: .opacity.animation(Motion.arrive), removal: .opacity.animation(Motion.leave)) } }

// A fade in which the part going away stops taking clicks at once, so the next click always reaches what replaced it
struct Fading: ViewModifier { let gone: Bool; func body(content: Content) -> some View { content.opacity(gone ? 0 : 1).allowsHitTesting(!gone) } }
extension AnyTransition { static var handover: AnyTransition { .modifier(active: Fading(gone: true), identity: Fading(gone: false)) } }

// A command in words. It darkens under the pointer. The current one of several stays dark, a dark one gets a line under the pointer, and one inside a sentence always has it.
struct Quiet: ButtonStyle {
    var strong = false, dark = false, current = false; @State private var hover = false; @Environment(\.isEnabled) private var on
    func makeBody(configuration c: Configuration) -> some View {
        c.label.foregroundStyle(on && (hover || strong || dark || current) ? Color.ink : .soft).underline(strong || dark, color: hover ? .ink : strong ? .line : .clear).opacity(c.isPressed ? 0.6 : 1).padding(6).contentShape(Rectangle()).padding(-6).onHover { hover = $0 }.animation(Motion.fade, value: hover).animation(Motion.fade, value: current)
    }
}

// One line to write a name on. It says why when a name cannot be used.
struct Field: View {
    let prompt: String; @State var text: String; let width: CGFloat, save: (String) -> String?, done: () -> Void
    @State private var refused: String?; @FocusState private var focus: Bool
    var body: some View {
        TextField(prompt, text: $text, prompt: Text(prompt).foregroundStyle(Color.soft)).textFieldStyle(.plain).font(.system(size: Grid.folded)).foregroundStyle(Color.ink).tint(.caret).focused($focus).frame(width: width)
            .overlay(alignment: .topLeading) { if let refused { Text(refused).font(.system(size: Grid.small)).foregroundStyle(Color.ink).fixedSize().offset(y: 22) } }
            .onAppear { DispatchQueue.main.async { focus = true } }.onChange(of: text) { refused = nil }.onExitCommand(perform: close)
            .onSubmit { refused = save(text); if let refused { AccessibilityNotification.Announcement(refused).post() } else { close() } }
    }
    func close() { focus = false; done() }
}
