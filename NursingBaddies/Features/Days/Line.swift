import SwiftUI

// One deadline. The same line is named on a folded day, listed on an open one and opened to be changed, so it moves instead of being replaced.
struct Line: View {
    // Fresh is what is not on the sheet yet: the line being typed, which goes there with a click, and the deadlines of a list, which open like any other
    @Environment(Store.self) var store; let w: Work, spot: Spot, grid: Grid; var fresh = false; let under: (CGPoint) -> Place?; @Binding var tall: Tall?
    @State private var near = false; @State private var carry: CGSize?; @GestureState private var held = false

    var listed: Bool { spot.form != .folded && spot.form != .cell }
    var isOpen: Bool { spot.form == .open }
    var isTyped: Bool { fresh && !store.isNew(w.id) }
    // What waits on the list leaves it, everything else is done or put back
    var waits: Bool { fresh || store.isNew(w.id) }
    var body: some View {
        let carried = store.carrying == w.id && carry != nil, awake = store.hover == .work(w.id) || store.cursor == .work(w.id), title = spot.base + CGFloat(spot.rows - 1) * Grid.step, name = spot.form == .cell && !spot.large ? store.brief(w, spot.words) : w.heading
        ZStack(alignment: .topLeading) {
            touch
            // Each row ends with a rule. The one under the pointer, and the open one, are a little darker.
            if listed {
                Group { Color.back.opacity(awake || isOpen ? 0.55 : 0); Rectangle().fill(Color.hair).frame(height: 1).frame(maxHeight: .infinity, alignment: .bottom) }.frame(width: grid.width, height: spot.height).offset(x: -spot.x).opacity(carried ? 0 : 1).animation(Motion.fade, value: awake).allowsHitTesting(false).accessibilityHidden(true)
            }
            // While it is carried only its name comes along, on a sheet of its own
            if carried { RoundedRectangle(cornerRadius: 9).fill(Color.page).shadow(color: .black.opacity(0.2), radius: 12, y: 4).frame(width: min(Ruler.width(name, spot.type), spot.words) + 24, height: title + 14).offset(x: -12).allowsHitTesting(false).accessibilityHidden(true) }
            Naming(w: w, spot: spot, name: name)
            // In a day of the Week page its subject and time stand under it
            if spot.large {
                ForEach(Array(store.piece(w, spot.words, large: true).under.enumerated()), id: \.offset) { _, u in Words(text: u.text, size: Grid.small, on: title + u.on, width: spot.words, rows: u.rows, leading: Grid.note, tone: .soft) }
                    .opacity(carried ? 0 : 1).allowsHitTesting(false).transition(.late)
            }
            // What has no column of its own stands under the description
            if spot.form == .full, spot.unders > 0 { Words(text: spot.cells.under, size: Grid.small, on: title + Grid.step, width: spot.words, rows: spot.unders, leading: Grid.note, tone: .soft).opacity(carried ? 0 : 1).allowsHitTesting(false).accessibilityHidden(true).transition(.late) }
            if listed, store.isNew(w.id) { RemoveWord(w: w, spot: spot, grid: grid) }
            if listed {
                if spot.on != .new {
                Tick(done: w.done, near: near, fresh: fresh).frame(width: Grid.hang, height: 24, alignment: .leading).contentShape(Rectangle()).onHover { near = $0 }
                    .onTapGesture { waits ? store.leaveOut(w) : store.tick(w) }.help(isTyped ? "Leave it out" : waits ? "\(store.leaving(w)) (Space)" : w.done ? "Put it back (Space)" : "Done (Space)")
                    .accessibilityElement().accessibilityLabel(waits ? store.leaving(w) : w.heading).accessibilityValue(waits ? "Not added" : w.done ? "Done" : "Not done").accessibilityAddTraits(.isButton).accessibilityAction { waits ? store.leaveOut(w) : store.tick(w) }
                    .opacity(carried ? 0 : 1).offset(x: -spot.lead, y: spot.base - spot.size * Ruler.capital / 2 - 12).transition(.late)
                }
                Group {
                    TableRow(w: w, spot: spot, grid: grid, awake: awake, fixed: isTyped || store.erased.contains(w.id)).transition(.late)
                    if isOpen {
                        Details(w: w, spot: spot, apart: grid.apart).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measure($0) }
                            .offset(y: Ruler.top(Grid.small, on: title + Grid.step)).transition(.asymmetric(insertion: .opacity.animation(Motion.arrive), removal: .handover.animation(Motion.leave)))
                    }
                }.opacity(carried ? 0 : 1)
            }
        }
        .contextMenu { if !isTyped { LineMenu(w: w) } }
        .dropDestination(for: URL.self) { urls, _ in if !fresh { store.attach(urls, to: w.id) }; return !fresh && !urls.isEmpty }
        .popover(isPresented: Binding(get: { store.dating == w.id }, set: { if !$0, store.dating == w.id { store.dating = nil } }), attachmentAnchor: .rect(.rect(datingAt)), arrowEdge: .bottom) { DayPicker(w: w) }
        .accessibilityElement(children: isOpen ? .contain : .ignore).accessibilityLabel(isOpen ? "" : isTyped ? "New: \(w.heading), \(store.understood(w)), \(store.dated(w))" : store.spoken(w)).accessibilityAddTraits(isOpen ? [] : .isButton)
        .accessibilityAction { isTyped ? store.submit() : store.approach(w.id) }
        .accessibilityActions { if waits, !isOpen { Button(store.leaving(w)) { store.leaveOut(w) }; if !isTyped { Button("Edit") { store.approach(w.id) } } } else if !isOpen { Button(w.done ? "Put back" : "Done") { store.tick(w) }; if !w.done { Button(store.isNow(w) ? "Not today" : "Work on it today") { store.isNow(w) ? store.rest(w) : store.start(w) } } } }
        // The names on a folded line are read with the line itself
        .accessibilityHidden(!listed).accessibilitySortPriority(-Double(spot.turn))
        // Between days and subjects the lines cross each other, so they step back while they travel. A list stays where it is.
        .phaseAnimator([false, true], trigger: fresh ? .days : store.page) { c, away in c.opacity(away && !Motion.still ? 0.25 : 1) } animation: { $0 ? .easeOut(duration: 0.16) : .easeInOut(duration: 0.42) }
        // Titles that wait unseen are gone before they reach the first one, so they are never read through each other
        .animation(spot.shown ? Motion.arrive : Motion.leave) { $0.opacity(spot.shown ? 1 : 0) }.allowsHitTesting(spot.shown).offset(carried ? carry ?? .zero : .zero).offset(y: carried ? store.drift : 0).offset(x: spot.x, y: spot.y)
        // A drag the system ends by itself puts everything back
        .onChange(of: held) { if !held, carry != nil { withAnimation(Motion.flow) { carry = nil; if store.carrying == w.id { store.letGo() } } } }
    }

    // The month opens under the date, or under the title where there is no such column
    var datingAt: CGRect {
        guard listed else { return CGRect(x: 0, y: 0, width: min(120, spot.width), height: spot.height) }
        let c = grid.columns(spot.kind), s = c.date ?? c.time ?? c.title; return CGRect(x: s.x - spot.x, y: 0, width: s.width, height: spot.base + 12)
    }
    // The whole line takes clicks and can be carried by any part of it
    var touch: some View {
        Color.clear.frame(width: spot.width + spot.lead, height: spot.height).contentShape(Rectangle()).offset(x: -spot.lead)
            .onTapGesture { if isTyped { store.submit() } else if isOpen { Nib.take() } else if listed { store.approach(w.id) } else { store.unfold(spot.on) } }
            .gesture(carrying, isEnabled: !isTyped && !w.done && store.draft.isEmpty)
    }
    // The words at the top say what letting go over a line will do
    var carrying: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(Sheet.space)).updating($held) { _, on, _ in on = true }.onChanged { v in
            if carry == nil { withAnimation(Motion.fade) { store.carrying = w.id } }
            withAnimation(.linear(duration: 0.04)) { carry = v.translation }
            store.reach = v.location; store.drift = 0; store.pass(over: under(v.location))
        }.onEnded { _ in withAnimation(Motion.flow) { carry = nil; store.land(w) } }
    }
    func measure(_ h: CGFloat) {
        if tall?.id == w.id, abs((tall?.left ?? -9) - h) <= 0.5 { return }
        withAnimation(Motion.flow) { tall = Tall(id: w.id, left: h) }
    }
}

// The title. On an open deadline a click turns it into a field in the same place.
struct Naming: View {
    @Environment(Store.self) var store; let w: Work, spot: Spot, name: String
    @State private var text = ""; @FocusState private var focus: Bool; @State private var hadFocus = false
    var body: some View {
        let isOpen = spot.form == .open, editing = isOpen && store.naming == w.id
        ZStack(alignment: .topLeading) {
            Words(text: name + (spot.comma ? "," : ""), size: spot.type, on: spot.base, width: spot.words, rows: spot.rows, leading: Grid.step)
                .opacity(editing ? 0 : w.done || spot.quiet ? 0.62 : 1).allowsHitTesting(isOpen).pointerStyle(isOpen ? .horizontalText : nil).onTapGesture { store.naming = w.id }.accessibilityAddTraits(.isHeader).accessibilityAction(named: "Rename") { store.naming = w.id }.accessibilityHidden(editing)
            if editing {
                TextField("Name", text: $text, axis: .vertical).textFieldStyle(.plain).font(.system(size: spot.size)).tracking(Ruler.tracking(spot.size)).lineSpacing(Grid.step - spot.size * Ruler.natural).foregroundStyle(Color.ink).tint(.caret).frame(width: spot.words)
                    .focused($focus).onAppear { DispatchQueue.main.async { focus = true } }.onKeyPress(.return) { store.naming = nil; return .handled }.onExitCommand { text = w.title; store.naming = nil }.onChange(of: focus) { if focus { hadFocus = true } else if hadFocus { store.naming = nil } }
                    .offset(y: Ruler.top(spot.size, on: spot.base))
            }
        }.onChange(of: editing) { if editing { text = w.title; hadFocus = false } else { keep() } }
    }
    func keep() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines); if !t.isEmpty, t != w.title { store.edit(w.id) { $0.title = t } }
    }
}

struct LineMenu: View {
    @Environment(Store.self) var store; let w: Work
    var body: some View {
        if store.open != w.id { Button("Open") { store.approach(w.id) }; Divider() }
        if store.isNew(w.id) { Changes(w: w); Divider(); Button(store.leaving(w).capitalized) { store.leaveOut(w) } } else { written }
    }
    @ViewBuilder var written: some View {
        Button(w.done ? "Put Back" : "Done") { store.tick(w) }
        if !w.done { if store.isNow(w) { Button("Not Today") { store.rest(w) } } else { Button("Work on It Today") { store.start(w) } } }
        Divider(); Changes(w: w); Divider(); Button("Delete", role: .destructive) { store.remove(w) }
    }
}

// Everything about a deadline that can be changed, for its own menu and the one in the menu bar
struct Changes: View {
    static let names = ["Move To", "Subject", "Type", "Priority", "Status"]
    @Environment(Store.self) var store; let w: Work
    var body: some View {
        Menu("Move To") {
            Button("Today") { store.move(w.id, to: store.today) }; Button("Tomorrow") { store.move(w.id, to: store.today.adding(1)) }
            ForEach(2..<8, id: \.self) { n in let d = store.today.adding(n); Button(d.says("EEEE, MMMM d")) { store.move(w.id, to: d) } }
            Divider(); Button("Choose a Day\u{2026}") { store.dating = w.id }; if w.due != nil { Button("No Date") { store.move(w.id, to: nil) } }
        }
        Menu("Subject") { SubjectChoices(w: w) }
        Menu("Type") { TypeChoices(w: w) }
        Menu("Priority") { Choices(options: priorities, current: w.priority) { p in store.edit(w.id) { $0.priority = p } } }
        Menu("Status") { Choices(options: statuses, current: w.status) { store.setStatus(w, $0) } }
    }
}

struct Choices: View {
    let options: [String], current: String; let set: (String) -> Void
    var body: some View { ForEach(options, id: \.self) { o in Toggle(o, isOn: Binding(get: { o == current }, set: { _ in set(o) })) } }
}
