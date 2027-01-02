import SwiftUI

// The two columns beside a title: subject and kind, date and state. Opening the deadline underlines them where they stand, and each offers what it could be instead.
struct Facts: View {
    @Environment(Store.self) var store; let w: Work, spot: Spot, grid: Grid, awake: Bool; @Binding var tall: Tall?
    var isOpen: Bool { spot.form == .open }
    var marked: Bool { awake || store.pointed == .work(w.id) }
    var body: some View {
        let c = spot.cells, left = grid.subject - grid.title, right = grid.due - grid.title
        ZStack(alignment: .topLeading) {
            cell(.subject, c.subject, 0, left); cell(.type, c.kind, 1, left); cell(.priority, c.weight, 2, left)
            cell(.date, c.due, 0, right); cell(.status, c.state, 1, right); cell(.time, c.time, 2, right)
            if isOpen {
                Reason(w: w).frame(width: grid.right - grid.subject, alignment: .leading).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
                    var t = tall?.id == w.id ? tall! : Tall(id: w.id); if abs((t.right ?? -9) - h) > 0.5 { t.right = h; withAnimation(Motion.flow) { tall = t } }
                }.offset(x: left, y: Ruler.flow(Grid.note, on: spot.base + Grid.last)).transition(.late)
            }
        }
    }
    @ViewBuilder func cell(_ f: Fact, _ s: String, _ row: CGFloat, _ x: CGFloat) -> some View {
        if !s.isEmpty {
            let asks = asked(f), hides = gives(f), size = row == 0 ? Grid.text : Grid.small, wide = (x < grid.due - grid.title ? grid.due - Grid.gap : grid.right) - grid.title - x
            Cell(text: s, size: size, width: isOpen ? max(wide, Ruler.width(s, size) + 2) : wide, open: isOpen || asks, strong: isOpen || marked && !asks, control: AnyView(choice(f, s))).animation(Motion.fade) { $0.opacity(hides ? 0 : 1) }.offset(x: x, y: Ruler.top(size, on: spot.base + row * Grid.step)).transition(.late)
        }
    }
    // A new deadline without a subject or a day asks for it where that would stand
    func asked(_ f: Fact) -> Bool { !isOpen && spot.on == .new && store.isNew(w.id) && !store.erased.contains(w.id) && (f == .subject && w.subject.isEmpty || f == .date && w.due == nil && w.loose.isEmpty) }
    // In a narrow window the word that takes it off the list needs the room of a date or a time
    func gives(_ f: Fact) -> Bool {
        guard marked, !isOpen, spot.on == .new, store.isNew(w.id), f == .date || f == .status else { return false }
        let end = spot.ending(RemoveWord.word(w, store), grid); return end.covers && end.row == (f == .date ? 0 : 1)
    }
    @ViewBuilder func choice(_ f: Fact, _ s: String) -> some View {
        switch f {
        case .date, .time:
            Button { store.dating = w.id } label: { Color.clear.contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(f == .date ? "Due: \(s)" : "Time: \(s)")
                .popover(isPresented: Binding(get: { isOpen && store.dating == w.id && f == .date }, set: { if !$0, store.dating == w.id { store.dating = nil } }), arrowEdge: .bottom) { DayPicker(w: w) }
        case .type: menu(s, "Type") { TypeChoices(w: w) }
        case .priority: menu(s, "Priority") { Choices(options: priorities, current: w.priority) { v in store.edit(w.id) { $0.priority = v } } }
        case .status: menu(s, "Status") { Choices(options: statuses, current: w.status) { store.setStatus(w, $0) } }
        case .subject: menu(s, "Subject") { SubjectChoices(w: w) }
        case .lead: EmptyView()
        }
    }
    func menu<C: View>(_ s: String, _ name: String, @ViewBuilder _ content: () -> C) -> some View {
        Menu { content() } label: { Color.clear.contentShape(Rectangle()) }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).accessibilityLabel("\(name): \(s)")
    }
}

// One fact. The words stay where they are; the control lies over them once the deadline is open.
struct Cell: View {
    let text: String, size: CGFloat, width: CGFloat, open: Bool, strong: Bool, control: AnyView; @State private var hover = false
    var body: some View {
        Text(text).font(.system(size: size)).lineLimit(1).truncationMode(.tail).foregroundStyle(strong ? Color.ink : .soft).contentTransition(.opacity).accessibilityHidden(true)
            .overlay(alignment: .bottom) { Rectangle().fill(hover ? Color.ink : .line).frame(height: 1).offset(y: 1).opacity(open ? 1 : 0) }
            .overlay { if open { control.onHover { hover = $0 } } }.allowsHitTesting(open)
            .frame(width: width, alignment: .leading).animation(Motion.fade, value: hover).animation(Motion.fade, value: strong)
    }
}

// Why it is under Today, or when it will be
struct Reason: View {
    @Environment(Store.self) var store; let w: Work
    var body: some View {
        Flow(space: Grid.small * 0.27, leading: Grid.note) {
            ForEach(Array(store.reason(w).enumerated()), id: \.offset) { _, p in
                if p.fact == .lead { Menu { LeadChoices(w: w) } label: { Phrase(text: p.text) }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().accessibilityLabel("How early: \(p.text)") }
                else { Text(p.text).foregroundStyle(Color.soft).fixedSize().accessibilityHidden(true) }
            }
        }.font(.system(size: Grid.small)).accessibilityElement(children: .contain).accessibilityLabel(store.reason(w).map(\.text).joined(separator: " "))
    }
}
// Words in running text that can be changed
struct Phrase: View {
    let text: String; @State private var hover = false
    var body: some View { Text(text).foregroundStyle(Color.ink).underline(true, color: hover ? .ink : .line).contentTransition(.opacity).contentShape(Rectangle()).onHover { hover = $0 }.animation(Motion.fade, value: hover) }
}

// What stands under the title of an open deadline: the note, the files, and what else can be done with it
struct Details: View {
    @Environment(Store.self) var store; let w: Work, spot: Spot, apart: CGFloat; @State private var linking = false; @FocusState private var noting: Bool; @State private var place: TextSelection?
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                TextField("Note", text: note, selection: $place, prompt: Text(Store.prompt).foregroundStyle(Color.soft), axis: .vertical).textFieldStyle(.plain).lineSpacing(Grid.note - Grid.small * Ruler.natural).foregroundStyle(Color.ink).tint(.caret)
                    .focused($noting).onChange(of: noting) { if noting { store.beginNote(w) } else { store.endNote() } }.onExitCommand { noting = false }.onKeyPress(.return, phases: .down) { e in if e.modifiers.isEmpty { noting = false; return .handled }; return .ignored }
                    .onChange(of: store.jotting) { if store.jotting { noting = true; DispatchQueue.main.async { place = TextSelection(insertionPoint: note.wrappedValue.endIndex) } } }
                FileList(w: w, linking: $linking).padding(.top, w.files.isEmpty && !linking ? 0 : 2)
            }.padding(.bottom, 1).frame(minHeight: Grid.above(spot.rows), alignment: .top)
            Flow(space: apart, leading: Grid.row) {
                ForEach(store.commands(w), id: \.self) { c in Button(c.rawValue) { run(c) }.accessibilityLabel(c == .delete ? "Delete \(w.heading)" : c.rawValue) }
            }.buttonStyle(Quiet(dark: true))
        }.font(.system(size: Grid.small)).frame(width: spot.words, alignment: .leading)
    }
    func run(_ c: Command) {
        switch c {
        case .putBack: store.tick(w)
        case .rest: store.rest(w)
        case .start: store.start(w)
        case .file: FileList.choose(for: w, in: store)
        case .link: linking = true
        case .delete: store.remove(w)
        case .leave: store.leaveOut(w)
        }
    }
    // Looked up by id, so a field that is still closing never reaches for a deleted item
    var note: Binding<String> {
        let id = w.id; return Binding(get: { store.work(id)?.note ?? "" }, set: { store.note(id, $0) })
    }
}

// Sets pieces as running text, so one of them can be a menu
struct Flow: Layout {
    let space: CGFloat, leading: CGFloat
    private func lay(_ width: CGFloat, _ all: Subviews) -> (places: [CGPoint], height: CGFloat) {
        let sizes = all.map { $0.sizeThatFits(.unspecified) }; var x: CGFloat = 0, y: CGFloat = 0, places: [CGPoint] = [], i = 0
        while i < all.count {
            if x > 0, x + sizes[i].width > width { x = 0; y += leading }
            places.append(CGPoint(x: x, y: y + (leading - sizes[i].height) / 2)); x += sizes[i].width + space; i += 1
        }
        return (places, y + leading)
    }
    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { let w = p.width ?? 640; return CGSize(width: w, height: lay(w, subviews).height) }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) { for (s, p) in zip(subviews, lay(b.width, subviews).places) { s.place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: .unspecified) } }
}

// Her subjects, then lecture, RLE or lab, then the other semesters
struct SubjectChoices: View {
    @Environment(Store.self) var store; let w: Work
    var body: some View {
        ForEach(store.terms.first { $0.id == w.term }?.subjects ?? []) { s in pick(s.name, w.subject == s.name) { $0.subject = s.name } }
        Divider()
        ForEach(Subject.parts, id: \.self) { p in pick(p, w.part == p) { $0.part = $0.part == p ? "" : p } }
        if store.terms.count > 1 {
            Divider()
            Menu("Another Semester") { ForEach(store.terms.reversed().filter { $0.id != w.term }) { t in Menu(t.name) { ForEach(t.subjects) { s in Button(s.name) { store.edit(w.id, "Moved to \(t.name)") { $0.subject = s.name; $0.term = t.id } } } } } }
        }
    }
    func pick(_ name: String, _ on: Bool, _ set: @escaping (inout Work) -> Void) -> some View { Toggle(name, isOn: Binding(get: { on }, set: { _ in store.edit(w.id, nil, set) })) }
}

struct TypeChoices: View {
    @Environment(Store.self) var store; let w: Work
    var body: some View { Choices(options: types, current: w.type) { v in store.edit(w.id) { $0.type = v } }; Divider(); Toggle("No Type", isOn: Binding(get: { w.type.isEmpty }, set: { _ in store.edit(w.id) { $0.type = "" } })) }
}

// How early it comes under Today. Without a choice of its own it follows its type.
struct LeadChoices: View {
    @Environment(Store.self) var store; let w: Work
    static let days = [0, 1, 2, 3, 4, 5, 6, 7, 10, 14, 21, 30]
    static func name(_ n: Int) -> String { n == 0 ? "On the Day" : "\(Store.ahead(n)) before".capitalized }
    var body: some View {
        let now = store.leadDays(w), usual = store.lead[w.type] ?? 2
        ForEach((LeadChoices.days + (LeadChoices.days.contains(now) ? [] : [now])).sorted(), id: \.self) { n in Toggle(LeadChoices.name(n), isOn: Binding(get: { n == now }, set: { _ in store.edit(w.id) { $0.lead = n } })) }
        if w.lead != nil, now != usual { Divider(); Button("As Usual, \(LeadChoices.name(usual))") { store.edit(w.id) { $0.lead = nil } } }
    }
}

// A month to pick a day from. Days that already hold work are underlined, so she can see where there is room.
struct DayPicker: View {
    @Environment(Store.self) var store; let w: Work
    @State private var month: Date; @State private var at: Date; @State private var time: String; @State private var hover: Date?; @FocusState private var focus: Bool
    init(w: Work) { self.w = w; let d = w.due ?? cal.startOfDay(for: .now); _at = State(initialValue: d); _month = State(initialValue: monthStart(d)); _time = State(initialValue: w.time) }
    // Seven of them are as wide as the row of words under them
    static let cell: CGFloat = 42
    var body: some View {
        let days = monthDays(month), busyByDay = Dictionary(grouping: store.items.filter { $0.due != nil && !$0.done }, by: { $0.due! })
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 0) {
                Text(month.says("MMMM yyyy")).font(.system(size: 15)).foregroundStyle(Color.ink).contentTransition(.numericText()); Spacer()
                arrow("chevron.left", "Previous month", -1); arrow("chevron.right", "Next month", 1)
            }.padding(.leading, 9)
            VStack(spacing: 0) {
                HStack(spacing: 0) { ForEach(0..<7) { i in Text(days[i].says("EEEEE")).frame(width: DayPicker.cell, height: 22) } }.foregroundStyle(Color.soft).accessibilityHidden(true)
                ForEach(0..<6) { r in HStack(spacing: 0) { ForEach(0..<7) { c in cell(days[r * 7 + c], busy: busyByDay[days[r * 7 + c]] ?? []) } } }
            }
            .focusable().focused($focus).focusEffectDisabled()
            .onKeyPress(.leftArrow) { step(-1) }.onKeyPress(.rightArrow) { step(1) }.onKeyPress(.upArrow) { step(-7) }.onKeyPress(.downArrow) { step(7) }.onKeyPress(.return) { pick(at); return .handled }
            HStack(spacing: 18) {
                Button("Today") { pick(store.today) }; Button("Tomorrow") { pick(store.today.adding(1)) }; Button("No date") { pick(nil) }; Spacer(minLength: 0)
                TextField("Time", text: $time, prompt: Text(verbatim: "")).textFieldStyle(.plain).frame(width: 58).multilineTextAlignment(.trailing).foregroundStyle(Color.ink).tint(.caret).onSubmit { keepTime(); store.dating = nil }
                    // The system sets its own hint at the left, whatever side the text is on
                    .overlay(alignment: .trailing) { if time.isEmpty { Text("Time").foregroundStyle(Color.soft).allowsHitTesting(false).accessibilityHidden(true) } }
            }.buttonStyle(Quiet()).padding(.horizontal, 9)
        }
        .font(.system(size: 13)).padding(16).onAppear { focus = true }.onDisappear(perform: keepTime)
    }
    func cell(_ d: Date, busy: [Work]) -> some View {
        let on = at == d, inside = monthStart(d) == month
        return Button { pick(d) } label: {
            Text(d.says("d")).monospacedDigit().fontWeight(d == store.today ? .bold : .regular).underline(!busy.isEmpty, color: on ? .page : .ink)
                .foregroundStyle(on ? Color.page : inside ? .ink : .soft).frame(width: DayPicker.cell, height: 30)
                .background { Capsule().fill(on ? Color.ink : hover == d ? Color.line.opacity(0.4) : .clear).frame(width: 30, height: 26) }.contentShape(Rectangle())
        }.buttonStyle(.plain).onHover { hover = $0 ? d : hover == d ? nil : hover }
            .help(busy.isEmpty ? "" : busy.map(\.heading).joined(separator: "\n")).accessibilityLabel("\(d.says("EEEE, MMMM d"))\(busy.isEmpty ? "" : ", \(store.count(busy.count))")").accessibilityAddTraits(on ? .isSelected : [])
    }
    func arrow(_ symbol: String, _ name: String, _ n: Int) -> some View {
        Button { withAnimation(Motion.fade) { month = cal.date(byAdding: .month, value: n, to: month)! } } label: { Image(systemName: symbol).font(.system(size: 11, weight: .medium)).frame(width: 30, height: 24).contentShape(Rectangle()) }.buttonStyle(Quiet()).help(name).accessibilityLabel(name)
    }
    func pick(_ d: Date?) { store.dating = nil; if d != w.due || !w.loose.isEmpty { store.move(w.id, to: d) } }
    func keepTime() { let t = clocked(time.trimmingCharacters(in: .whitespaces)); if t != w.time, store.work(w.id) != nil { store.edit(w.id) { $0.time = t } } }
    func step(_ n: Int) -> KeyPress.Result { at = at.adding(n); if !monthDays(month).contains(at) || abs(n) == 1 && monthStart(at) != month { month = monthStart(at) }; return .handled }
}
