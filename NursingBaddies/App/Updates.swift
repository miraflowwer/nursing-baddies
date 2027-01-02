import SwiftUI
import Sparkle

@MainActor @Observable final class Updates: NSObject, SPUUserDriver {
    static let shared = Updates()
    private static let preference = "installUpdatesAutomatically"
    var automatic = UserDefaults.standard.object(forKey: preference) as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(automatic, forKey: Self.preference)
            countdown = UpdateCountdown()
        }
    }
    var menuDraft = ""
    var transfers = 0
    private var countdown = UpdateCountdown()
    private var offer: ((SPUUserUpdateChoice) -> Void)?
    private var ready: ((SPUUserUpdateChoice) -> Void)?
    private var timer: Timer?
    private weak var store: Store?
    private var updater: SPUUpdater?
    private var manualCheck = false
    private(set) var status: String?
    private(set) var safe = false
    private(set) var installing = false
    var running: Bool { updater != nil }
    var available: Bool { offer != nil }
    var label: String {
        if let seconds = countdown.remaining { return "Update Now · \(seconds)s" }
        return "Update Now"
    }

    func start(_ store: Store) {
        guard !Backup.testing, updater == nil, Release.updates(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) else { return }
        self.store = store
        let engine = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: nil)
        do { try engine.start() }
        catch { store.say(error.localizedDescription, undo: false); return }
        updater = engine
        check()
        _ = Timer.scheduledTimer(withTimeInterval: 15 * 60, repeats: true) { _ in
            MainActor.assumeIsolated { Updates.shared.check() }
        }
    }

    func check(manual: Bool = false) {
        guard let updater, !updater.sessionInProgress else { return }
        manualCheck = manual
        updater.checkForUpdates()
    }

    func pause() { countdown = UpdateCountdown(); safe = false }

    private func mayRestart() -> Bool {
        guard let store, store.canRestart, menuDraft.isEmpty, transfers == 0,
              NSApp.isActive, NSApp.modalWindow == nil, let window = NSApp.keyWindow,
              window === Nib.current?.window,
              window.isVisible, window.occlusionState.contains(.visible), window.attachedSheet == nil,
              !(window.firstResponder is NSTextView) || window.firstResponder is Nib else { return false }
        return true
    }

    private func observeSafety() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in
            MainActor.assumeIsolated { Updates.shared.tick() }
        }
        tick()
    }

    private func tick() {
        safe = mayRestart()
        if ready != nil {
            if safe { relaunch() }
            return
        }
        if countdown.advance(at: ProcessInfo.processInfo.systemUptime, automatic: automatic, safe: safe) {
            install()
        }
    }

    func install() {
        guard let offer, mayRestart() else { return }
        self.offer = nil
        countdown = UpdateCountdown()
        timer?.invalidate()
        status = "Downloading update…"
        offer(.install)
    }

    private func relaunch() {
        guard let store, let ready else { return }
        store.flush()
        guard mayRestart() else { return }
        self.ready = nil
        timer?.invalidate()
        installing = true
        status = "Restarting…"
        ready(.install)
    }

    func showUpdateFound(with item: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        status = nil
        offer = reply
        observeSafety()
    }

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        status = "Update ready"
        ready = reply
        observeSafety()
    }

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: false, sendSystemProfile: false))
    }
    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        if manualCheck { status = "Checking for updates…" }
    }
    func showUpdateNotFoundWithError(_ error: Error, acknowledgement: @escaping () -> Void) {
        if manualCheck { store?.say("You’re up to date", undo: false) }
        acknowledgement()
    }
    func showUpdaterError(_ error: Error, acknowledgement: @escaping () -> Void) {
        if manualCheck || status != nil { store?.say(error.localizedDescription, undo: false) }
        acknowledgement()
    }
    func showDownloadDidStartExtractingUpdate() { status = "Preparing update…" }
    func showInstallingUpdate(withApplicationTerminated terminated: Bool, retryTerminatingApplication retry: @escaping () -> Void) {
        if !terminated { installing = false; status = "Quit to finish updating" }
    }
    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { acknowledgement() }
    func dismissUpdateInstallation() {
        timer?.invalidate()
        offer = nil
        ready = nil
        status = nil
        installing = false
        countdown = UpdateCountdown()
    }
    func showDownloadInitiated(cancellation: @escaping () -> Void) {}
    func showDownloadDidReceiveExpectedContentLength(_ length: UInt64) {}
    func showDownloadDidReceiveData(ofLength length: UInt64) {}
    func showExtractionReceivedProgress(_ progress: Double) {}
    func showUpdateReleaseNotes(with data: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: Error) {}
}
