import SwiftUI
import UserNotifications
import ServiceManagement
import Observation

struct Root: View {
    @Environment(Store.self) var store; @State private var lift: CGFloat = 0; @State private var tall: Tall?
    static let smallest = CGSize(width: 820, height: 600)
    var body: some View {
        GeometryReader { g in
            let grid = Grid(width: max(g.size.width, 400), height: g.size.height, lift: lift), typed = store.typed(store.heard), plan = store.plan(grid, typed, tall: tall)
            ZStack(alignment: .topLeading) {
                Color.page
                Group { Sheet(grid: grid, plan: plan, typed: typed, tall: $tall); Header(grid: grid, stops: plan.stops, lift: $lift) }.environment(\.under) { plan.place(at: $0) }.disabled(store.viewing != nil).accessibilityHidden(store.viewing != nil)
                if let a = store.attachment(store.viewing) { Viewer(a: a, grid: grid).id(a.id).transition(.handover) }
            }
        }
        .ignoresSafeArea().foregroundStyle(Color.ink).background(TitleBar()).frame(minWidth: Root.smallest.width, minHeight: Root.smallest.height)
        .onChange(of: store.viewing) { if store.viewing == nil { DispatchQueue.main.async { Nib.take() } } }
        .alert(store.deaf?.title ?? "", isPresented: Binding(get: { store.deaf != nil }, set: { if !$0 { store.deaf = nil } })) {
            if store.deaf == .refused { Button("Open System Settings") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!) }; Button("Not Now", role: .cancel) {} } else { Button("OK") {} }
        } message: { Text(store.deaf?.reason ?? "") }
        .alert("Not everything was added", isPresented: Binding(get: { store.notAdded != nil }, set: { if !$0 { store.notAdded = nil } })) { Button("OK") {} } message: { Text(store.notAdded ?? "") }
        .alert("There is a problem with your saved work", isPresented: Binding(get: { store.problem != nil }, set: { if !$0 { store.problem = nil } })) { Button("OK") {} } message: { Text(store.problem ?? "") }
    }
}

// An empty toolbar gives the hidden title bar its full height, so the window buttons sit level with the line she writes on
struct TitleBar: NSViewRepresentable {
    final class Probe: NSView {
        private var hands: NSKeyValueObservation?, keys: Any?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow(); if let keys { NSEvent.removeMonitor(keys) }; keys = nil; guard let w = window else { return }
            let bar = NSToolbar(identifier: "page"); bar.allowsUserCustomization = false; w.toolbar = bar; w.toolbarStyle = .unified; w.titlebarSeparatorStyle = .none
            hands = w.observe(\.firstResponder) { _, _ in Nib.settle() }; keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { Nib.takes($0) ? nil : $0 }
        }
    }
    func makeNSView(context: Context) -> NSView { Probe() }
    func updateNSView(_ v: NSView, context: Context) {}
}

// The same sheet in the menu bar: the line she writes on or speaks to, the rule under it, today, what can be started early, and what comes after it
struct Glance: View {
    @Environment(Store.self) var store; @Environment(\.openWindow) var openWindow; @Bindable private var updates = Updates.shared
    private var text: String { get { updates.menuDraft } nonmutating set { updates.menuDraft = newValue } }
    static let most = 6, early = 5, next = 3, pen: CGFloat = 22, microphone: CGFloat = 19, width: CGFloat = 400
    var body: some View {
        let all = store.opened, bound = all.filter(store.isBound), early = all.filter(store.isEarly), next = Array(all.filter { !store.isNow($0) && $0.due != nil }.prefix(Glance.next)), new = text.isEmpty ? [] : store.proposed(text)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                TextField("Write what is due", text: $updates.menuDraft, prompt: Text("Write or say what is due").foregroundStyle(Color.soft)).textFieldStyle(.plain).font(.system(size: Glance.pen)).tracking(Ruler.tracking(Glance.pen)).tint(.caret)
                    .onSubmit { if !new.isEmpty { store.add(new); text = "" } }.onChange(of: text) { if text.contains(where: \.isNewline) { text = text.split(whereSeparator: \.isNewline).joined(separator: " ") } }
                // Her words need the large line, so they are heard there
                Microphone(size: Glance.microphone) { show(nil); store.beginTalk() }.padding(.trailing, -Microphone.slack(Glance.microphone))
            }
            Rectangle().fill(Color.caret).frame(height: 2).padding(.top, 5)
            if !new.isEmpty { VStack(alignment: .leading, spacing: 3) { ForEach(Array(new.prefix(Glance.next).enumerated()), id: \.offset) { _, w in Text("\(w.heading), \([store.understood(w).lowercased(), store.dated(w).lowercased()].filter { !$0.isEmpty }.joined(separator: ", "))").fixedSize(horizontal: false, vertical: true) } }.font(.system(size: Grid.small)).foregroundStyle(Color.soft).padding(.top, 8) }
            head("Today", store.today.says("EEEE, MMMM d"))
            if bound.isEmpty { Text(store.statement).font(.system(size: Grid.folded)).padding(.vertical, 6) }
            lines(bound, Glance.most)
            if !early.isEmpty { part("Start early"); lines(early, Glance.early) }
            if !next.isEmpty { part("After that"); ForEach(next) { GlanceLine(w: $0) { show($0) } } }
            Button(store.batch.isEmpty ? "Open Nursing Baddies" : "Look over \(store.batch.count == 1 ? "the new deadline" : "the \(store.spelled(store.batch.count)) new deadlines")") { show(nil) }.buttonStyle(Quiet()).font(.system(size: Grid.small)).padding(.top, 16)
        }.foregroundStyle(Color.ink).padding(20).frame(width: Glance.width, alignment: .leading).background(Color.page)
    }
    @ViewBuilder func lines(_ all: [Work], _ most: Int) -> some View {
        ForEach(all.prefix(most)) { GlanceLine(w: $0) { show($0) } }
        if all.count > most { Text("and \(store.spelled(all.count - most)) more").font(.system(size: Grid.small)).foregroundStyle(Color.soft).padding(.leading, Grid.hang).padding(.vertical, 5) }
    }
    @ViewBuilder func part(_ name: String) -> some View { Rectangle().fill(Color.hair).frame(height: 1).padding(.top, 14); head(name, "") }
    func head(_ name: String, _ more: String) -> some View {
        HStack { Text(name); Spacer(); Text(more).foregroundStyle(Color.soft) }.font(.system(size: Grid.small)).padding(.top, 10).padding(.bottom, 3).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
    func show(_ w: Work?) { openWindow(id: "main"); NSApp.activate(); if let w { store.approach(w.id) } }
}
struct GlanceLine: View {
    @Environment(Store.self) var store; let w: Work, open: (Work) -> Void; @State private var near = false; @State private var hover = false
    var body: some View {
        HStack(spacing: 0) {
            Button { store.tick(w) } label: { Tick(done: w.done, near: near).frame(width: Grid.hang, height: 28, alignment: .leading).contentShape(Rectangle()) }.buttonStyle(.plain).onHover { near = $0 }.help("Done").accessibilityLabel("Mark \(w.heading) as done")
            Button { open(w) } label: { HStack(spacing: 0) { Text(w.heading).font(.system(size: Grid.folded)).lineLimit(1); Spacer(minLength: 12); Text(store.dated(w)).font(.system(size: Grid.small)).foregroundStyle(hover ? Color.ink : .soft).lineLimit(1).fixedSize() }.frame(height: 28).contentShape(Rectangle()) }.buttonStyle(.plain).help("Open")
        }.onHover { hover = $0 }.animation(Motion.fade, value: hover)
    }
}

struct AppMenus: Commands {
    let store: Store; let reminder: DailyReminder; let login: LoginItem; @Environment(\.openWindow) private var openWindow
    @Bindable var updates = Updates.shared
    var at: Work? { store.chosen }
    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Divider()
            Button("Check for Updates…") { updates.check(manual: true) }.disabled(updates.available || updates.status != nil)
            Toggle("Install Updates Automatically", isOn: $updates.automatic)
            Divider()
            Menu("Daily Reminder") {
                Toggle("Off", isOn: Binding(get: { reminder.hour == 0 }, set: { if $0 { reminder.choose(0) } }))
                Divider()
                ForEach(Daily.hours, id: \.self) { h in
                    Toggle(Daily.hourLabel(h), isOn: Binding(get: { reminder.hour == h }, set: { if $0 { reminder.choose(h) } else { reminder.choose(0) } }))
                }
            }
            Toggle("Open at Login", isOn: Binding(get: { login.enabled }, set: { _ in login.toggle() }))
        }
        CommandGroup(replacing: .newItem) {
            Button("New Deadline") { write() }.keyboardShortcut("n")
            Button(store.talk == nil ? "Say What Is Due" : "Stop Listening") { if store.talk == nil { write(); store.beginTalk() } else { store.endTalk() } }.keyboardShortcut("l")
            let next = Term.after(store.terms.last?.id ?? 11)
            if !store.terms.contains(where: { $0.id == next }) { Button("Start \(Term.name(next))") { if store.page != .home { store.show(.home) }; store.unfold(.next(next)) } }
            Divider()
            Button("Back Up\u{2026}") { Records.backUp(store) }; Button("Restore\u{2026}") { Records.restore(store) }; if !Store.imported.isEmpty { Button("Start Again From Your Sheet\u{2026}") { Records.startAgain(store) } }
        }
        CommandGroup(replacing: .undoRedo) {
            // Words still being written are undone first, then the last change to her work
            Button("Undo") { if let t = NSApp.keyWindow?.firstResponder as? NSTextView, !t.string.isEmpty || !(t is Nib), t.undoManager?.canUndo == true { t.undoManager?.undo() } else { store.undo() } }.keyboardShortcut("z")
        }
        CommandGroup(after: .pasteboard) { Divider(); Button("Find") { write() }.keyboardShortcut("f") }
        CommandGroup(before: .toolbar) {
            ForEach(Page.allCases, id: \.self) { p in Button(p.rawValue) { store.show(p) }.keyboardShortcut(KeyEquivalent(Character("\(p.key)"))) }
            Button("Next") { store.turn(true) }.keyboardShortcut("]").disabled(store.page == .days); Button("Previous") { store.turn(false) }.keyboardShortcut("[").disabled(store.page == .days); Divider()
        }
        CommandMenu("Deadline") {
            Button("Open") { if let at { store.approach(at.id) } }.keyboardShortcut("o").disabled(at == nil || store.open != nil)
            Button("Rename") { if let at { if store.open != at.id { store.approach(at.id) }; store.naming = at.id } }.keyboardShortcut("r").disabled(at == nil)
            Divider()
            Button(at?.done == true ? "Put Back" : "Done") { if let at { store.tick(at) } }.keyboardShortcut(.return).disabled(at == nil)
            if let at, store.isNow(at) { Button("Not Today") { store.rest(at) }.keyboardShortcut("t") } else { Button("Work on It Today") { if let at { store.start(at) } }.keyboardShortcut("t").disabled(at == nil || at?.done == true) }
            Button("Change the Date\u{2026}") { store.dating = at?.id }.keyboardShortcut("d").disabled(at == nil)
            Divider()
            if let at { Changes(w: at).environment(store) } else { ForEach(Changes.names, id: \.self) { Button($0) {}.disabled(true) } }
            Button("Add a File\u{2026}") { if let at { FileList.choose(for: at, in: store) } }.disabled(at == nil)
            Divider()
            Button("Delete") { if let at { store.remove(at) } }.keyboardShortcut(.delete).disabled(at == nil)
        }
    }
    // Also from a closed window
    func write() { openWindow(id: "main"); withAnimation(Motion.step) { store.viewing = nil; store.open = nil }; DispatchQueue.main.async { Nib.take() } }
}

@MainActor private func alertModal(_ title: String, _ text: String, _ buttons: [String]) -> Int {
    let a = NSAlert(); a.messageText = title; a.informativeText = text; buttons.forEach { a.addButton(withTitle: $0) }
    a.buttons.first { $0.title == "Not Now" || $0.title == "Cancel" }?.keyEquivalent = "\u{1B}"
    return a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
}

final class SystemReminderCenter: ReminderCenter {
    func pendingIDs() async -> [String] {
        await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
    }
    func remove(ids: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
    func add(_ reminder: PlannedReminder) async {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.dateComponents, repeats: false)
        let request = UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }
}

@Observable @MainActor final class DailyReminder: NSObject, UNUserNotificationCenterDelegate {
    var hour = 0
    @ObservationIgnored var openMain: (() -> Void)?
    @ObservationIgnored private weak var store: Store?
    @ObservationIgnored private let scheduler = ReminderScheduler(center: SystemReminderCenter())
    @ObservationIgnored private var permissionGen = 0
    @ObservationIgnored private var debounceTask: Task<Void, Never>?
    @ObservationIgnored private var started = false
    var needsFlush: Bool { debounceTask != nil || scheduler.inFlight > 0 }

    func attach(store: Store) {
        guard !NursingBaddies.shooting, !started else { return }
        started = true; self.store = store
        let saved = UserDefaults.standard.integer(forKey: Daily.hourKey)
        hour = Daily.hours.contains(saved) ? saved : 0
        scheduler.onCleared = { [weak self] in
            self?.saveScheduled(Daily.afterClear(scheduled: self?.loadScheduled(), now: Date(), calendar: .current))
        }
        scheduler.onReplaced = { [weak self] added in
            let now = Date(), c = Calendar.current, todayID = Daily.prefix + Daily.dayStamp(now, calendar: c)
            if let todayReq = added.first(where: { $0.id == todayID }), let h = todayReq.dateComponents.hour {
                self?.saveScheduled(ScheduledToday(day: Daily.dayStamp(now, calendar: c), hour: h))
            } else {
                self?.saveScheduled(Daily.afterClear(scheduled: self?.loadScheduled(), now: now, calendar: c))
            }
        }
        UNUserNotificationCenter.current().delegate = self
        for name in [Notification.Name.NSCalendarDayChanged, NSApplication.didBecomeActiveNotification, Notification.Name.NSSystemTimeZoneDidChange, Notification.Name.NSSystemClockDidChange] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.scheduleDebounced(delay: 0.2) }
            }
        }
        watchStore()
        if hour != 0 { scheduleDebounced(delay: 0.5) }
    }

    private func loadScheduled() -> ScheduledToday? {
        let d = UserDefaults.standard
        guard let day = d.string(forKey: Daily.sentDayKey) else { return nil }
        let h = d.integer(forKey: Daily.sentHourKey)
        return Daily.hours.contains(h) ? ScheduledToday(day: day, hour: h) : nil
    }

    private func saveScheduled(_ s: ScheduledToday?) {
        let d = UserDefaults.standard
        if let s { d.set(s.day, forKey: Daily.sentDayKey); d.set(s.hour, forKey: Daily.sentHourKey) }
        else { d.removeObject(forKey: Daily.sentDayKey); d.removeObject(forKey: Daily.sentHourKey) }
    }

    private func watchStore() {
        guard let store else { return }
        withObservationTracking {
            _ = store.items; _ = store.lead; _ = store.terms; _ = store.today
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.scheduleDebounced(delay: 1.0)
                self?.watchStore()
            }
        }
    }

    func choose(_ newHour: Int) {
        guard !NursingBaddies.shooting else { return }
        debounceTask?.cancel(); debounceTask = nil
        permissionGen += 1; let gen = permissionGen
        if newHour == 0 {
            hour = 0
            UserDefaults.standard.set(0, forKey: Daily.hourKey)
            scheduler.clear()
            return
        }
        guard Daily.hours.contains(newHour) else { return }
        Task { @MainActor in
            let center = UNUserNotificationCenter.current()
            var allowed = false
            let settings = await center.notificationSettings()
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral: allowed = true
            case .notDetermined: allowed = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            default: allowed = false
            }
            guard gen == self.permissionGen else { return }
            if !allowed {
                self.hour = 0
                UserDefaults.standard.set(0, forKey: Daily.hourKey)
                self.scheduler.clear()
                if alertModal("Notifications are turned off", "Allow notifications for Nursing Baddies in System Settings to get a daily reminder.", ["Open System Settings", "Not Now"]) == 0 {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                }
                return
            }
            self.hour = newHour
            UserDefaults.standard.set(newHour, forKey: Daily.hourKey)
            self.enqueueRefresh(forHour: newHour)
        }
    }

    private func scheduleDebounced(delay: Double) {
        guard !NursingBaddies.shooting, hour != 0 else { return }
        debounceTask?.cancel()
        let task = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            self.debounceTask = nil
            await self.refreshIfAuthorized()
        }
        debounceTask = task
    }

    func flushNow() async {
        guard !NursingBaddies.shooting else { return }
        if debounceTask != nil {
            debounceTask?.cancel(); debounceTask = nil
            await refreshIfAuthorized()
        }
        await scheduler.waitAll()
    }

    private func refreshIfAuthorized() async {
        guard !NursingBaddies.shooting, hour != 0 else { return }
        let chosen = hour
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard hour == chosen else { return }
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: break
        default: return
        }
        enqueueRefresh(forHour: chosen)
    }

    private func enqueueRefresh(forHour chosen: Int) {
        guard let store else { return }
        let items = store.items, lead = store.lead, terms = store.terms
        let now = Date(), skipDay = Daily.skipDay(scheduled: loadScheduled(), now: now, calendar: .current)
        scheduler.replace {
            Daily.plan(items: items, lead: lead, terms: terms, now: now, hour: chosen, calendar: .current, skipDay: skipDay)
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        let hour = (notification.request.trigger as? UNCalendarNotificationTrigger)?.dateComponents.hour
        await MainActor.run {
            let now = Date(), c = Calendar.current
            self.saveScheduled(ScheduledToday(day: Daily.dayStamp(now, calendar: c), hour: hour ?? c.component(.hour, from: now)))
        }
        return [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        await MainActor.run {
            self.store?.show(.days)
            self.openMain?()
        }
    }
}

@Observable @MainActor final class LoginItem {
    var enabled = false

    func refresh() {
        guard !NursingBaddies.shooting else { return }
        enabled = SMAppService.mainApp.status == .enabled
    }

    func toggle() {
        guard !NursingBaddies.shooting else { return }
        let service = SMAppService.mainApp
        if service.status == .enabled {
            do {
                try service.unregister()
                enabled = service.status == .enabled
            } catch {
                enabled = service.status == .enabled
                _ = alertModal("Could not turn off Open at Login", error.localizedDescription, ["OK"])
            }
        } else {
            do {
                try service.register()
                let next = service.status
                enabled = next == .enabled
                if next == .requiresApproval, alertModal("Approve in System Settings", "macOS needs your approval before Nursing Baddies can open at login.", ["Open System Settings", "Not Now"]) == 0 {
                    SMAppService.openSystemSettingsLoginItems()
                }
            } catch {
                let next = service.status
                enabled = next == .enabled
                if next == .requiresApproval {
                    if alertModal("Approve in System Settings", "macOS needs your approval before Nursing Baddies can open at login.", ["Open System Settings", "Not Now"]) == 0 {
                        SMAppService.openSystemSettingsLoginItems()
                    }
                } else {
                    _ = alertModal("Could not turn on Open at Login", error.localizedDescription, ["OK"])
                }
            }
        }
    }
}

struct MenuBarLabel: View {
    let listening: Bool
    let reminder: DailyReminder
    let delegate: AppDelegate
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Image(systemName: listening ? "mic.fill" : "checkmark.circle")
            .onAppear {
                let open: () -> Void = { openWindow(id: "main"); NSApp.activate() }
                reminder.openMain = open
                delegate.openMain = open
            }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    var store: Store?
    var reminder: DailyReminder?
    var login: LoginItem?
    var openMain: (() -> Void)? { didSet { if wantsOpen { wantsOpen = false; openMain?() } } }
    private var wantsOpen = false
    private var launchedAsLoginItem = false
    private var replying = false

    private static func isLoginEvent(_ event: NSAppleEventDescriptor?) -> Bool {
        guard let event, event.eventID == kAEOpenApplication else { return false }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    #if SHOOT
    private func describe(_ event: NSAppleEventDescriptor?) -> String {
        guard let event else { return "nil" }
        let prop = event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue
        return "class=\(event.eventClass) id=\(event.eventID) prop=\(prop.map(String.init) ?? "nil") isLogin=\(AppDelegate.isLoginEvent(event))"
    }

    private func testLog(_ msg: String) {
        if let path = ProcessInfo.processInfo.environment["NB_SELF_TEST_LOG"] {
            let line = (msg + "\n").data(using: .utf8)!
            if let h = FileHandle(forWritingAtPath: path) { h.seekToEndOfFile(); h.write(line); try? h.close() }
            else { FileManager.default.createFile(atPath: path, contents: line) }
        }
        fputs(msg + "\n", stderr)
    }
    #endif

    func applicationWillFinishLaunching(_ notification: Notification) {
        let ev = NSAppleEventManager.shared().currentAppleEvent
        #if SHOOT
        if Backup.testing, ProcessInfo.processInfo.environment["NB_SELF_TEST_LOGIN"] != nil {
            testLog("willFinish event: \(describe(ev))")
        }
        #endif
        if AppDelegate.isLoginEvent(ev) { launchedAsLoginItem = true }
    }

    func applicationDidBecomeActive(_ notification: Notification) { Updates.shared.check() }
    func applicationDidResignActive(_ notification: Notification) { Updates.shared.pause() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let store { Updates.shared.start(store) }
        let ev = NSAppleEventManager.shared().currentAppleEvent
        if AppDelegate.isLoginEvent(ev) { launchedAsLoginItem = true }
        #if SHOOT
        if Backup.testing, ProcessInfo.processInfo.environment["NB_SELF_TEST_LOGIN"] != nil {
            testLog("didFinish event: \(describe(ev)) launchedAsLoginItem=\(launchedAsLoginItem)")
            runLoginSelfTest()
        }
        #endif
        if !launchedAsLoginItem {
            if let openMain { openMain() } else { wantsOpen = true }
        }
        guard !NursingBaddies.shooting else { return }
        if let store { reminder?.attach(store: store) }
        login?.refresh()
        for name in [NSApplication.didBecomeActiveNotification, NSMenu.didBeginTrackingNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.login?.refresh() }
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { openMain?() }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        store?.flush()
        guard let reminder, reminder.needsFlush else { return .terminateNow }
        replying = false
        let finish: @MainActor () -> Void = { [weak self] in
            guard let self, !self.replying else { return }
            self.replying = true
            self.store?.flush()
            sender.reply(toApplicationShouldTerminate: true)
        }
        Task { @MainActor in await reminder.flushNow(); finish() }
        Task { @MainActor in try? await Task.sleep(for: .seconds(2)); finish() }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) { store?.flush() }

    #if SHOOT
    // Self-test driven by an external launcher with a real Apple event (guarded by Backup.testing)
    private func runLoginSelfTest() {
        func mainVisible() -> Bool { NSApp.windows.contains { $0.identifier?.rawValue == "main" && $0.isVisible } }
        let expectLogin = launchedAsLoginItem
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            self.testLog("after_3s login=\(expectLogin) visible=\(mainVisible()) frontmost=\(NSApp.isActive) openMainSet=\(self.openMain != nil)")
            if expectLogin {
                self.openMain?()
                try? await Task.sleep(for: .seconds(1))
                self.testLog("after_open visible=\(mainVisible())")
                NSApp.windows.first { $0.identifier?.rawValue == "main" }?.performClose(nil)
                try? await Task.sleep(for: .seconds(1))
                self.testLog("after_close alive=true visible=\(mainVisible())")
                self.openMain?()
                try? await Task.sleep(for: .seconds(1))
                self.testLog("after_reopen visible=\(mainVisible())")
                NSApp.windows.first { $0.identifier?.rawValue == "main" }?.performClose(nil)
                try? await Task.sleep(for: .seconds(0.5))
                _ = self.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false)
                try? await Task.sleep(for: .seconds(1))
                self.testLog("after_dock_reopen visible=\(mainVisible())")
            }
            NSApp.terminate(nil)
        }
    }
    #endif
}

@main struct NursingBaddies: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var store: Store
    @State private var reminder: DailyReminder
    @State private var login: LoginItem
    // Screen runs stay on December 31, 2026, the day their pictures and checks are written for, and behind whatever else is open
    static let shooting = Backup.testing
    init() {
        let s = NursingBaddies.shooting ? Store(file: Backup.home, today: day(2026, 12, 31)) : Store(file: Backup.home)
        if !NursingBaddies.shooting { s.followDays() }
        s.gathers = !NursingBaddies.shooting; s.endTalkWhenAway(); s.ears = MacEars(recording: NursingBaddies.shooting ? ProcessInfo.processInfo.environment["SAY"].map { URL(fileURLWithPath: $0) } : nil)
        let r = DailyReminder(), l = LoginItem()
        _store = State(initialValue: s)
        _reminder = State(initialValue: r)
        _login = State(initialValue: l)
        delegate.store = s; delegate.reminder = r; delegate.login = l
    }
    var body: some Scene {
        // MenuBarExtra stands first so main stays suppressed until AppDelegate sees whether macOS launched us at login
        MenuBarExtra { Glance().environment(store) } label: { MenuBarLabel(listening: store.talk?.stage == .listening, reminder: reminder, delegate: delegate) }.menuBarExtraStyle(.window)
        Window("Nursing Baddies", id: "main") { Root().environment(store).disabled(Updates.shared.installing).allowsWindowActivationEvents(NursingBaddies.shooting ? true : nil).task {
            wearBow()
            #if SHOOT
            if ProcessInfo.processInfo.environment["NB_SELF_TEST_LOGIN"] == nil { await Shoot(store).run() }
            #endif
        } }
            .windowStyle(.hiddenTitleBar).defaultSize(width: 1200, height: 800)
            .defaultLaunchBehavior(.suppressed).commands { AppMenus(store: store, reminder: reminder, login: login) }
    }
}
