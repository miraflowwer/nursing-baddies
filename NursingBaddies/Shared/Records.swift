import SwiftUI
import UniformTypeIdentifiers

// Backing up, restoring and starting again, from the File menu
@MainActor enum Records {
    private static func ask(_ title: String, _ text: String, _ buttons: [String]) -> Int {
        let a = NSAlert(); a.messageText = title; a.informativeText = text; buttons.forEach { a.addButton(withTitle: $0) }
        a.buttons.first { $0.title == "Cancel" }?.keyEquivalent = "\u{1B}"
        return a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
    }

    static func backUp(_ store: Store, then next: (() -> Void)? = nil) {
        let p = NSSavePanel(); p.allowedContentTypes = [.zip]; p.nameFieldStringValue = "Nursing Baddies \(Date().says("yyyy-MM-dd")).zip"
        guard p.runModal() == .OK, let url = p.url else { return }
        var b = store.backup; b.folder = store.files?.deletingLastPathComponent(); let all = b, files = store.files, gone = b.missing
        // Large files take a while, so the window stays alive meanwhile
        store.say("Backing up", undo: false)
        Updates.shared.transfers += 1
        Task {
            defer { Updates.shared.transfers -= 1 }
            do {
                try await Task.detached { try all.pack(to: url, files: files) }.value
                store.say("Backed up \(store.count(all.items.count))", undo: false)
                if gone > 0 { _ = ask("Some files were not backed up", "\(gone == 1 ? "1 attached file is" : "\(gone) attached files are") missing from the app\u{2019}s folder and could not be included.", ["OK"]) }
                next?()
            } catch { _ = ask("The backup was not saved", error.localizedDescription, ["OK"]) }
        }
    }

    static func restore(_ store: Store) {
        let p = NSOpenPanel(); p.allowedContentTypes = [.zip, .json]; p.message = "Choose a Nursing Baddies backup"; p.prompt = "Choose"
        guard p.runModal() == .OK, let url = p.url else { return }
        Updates.shared.transfers += 1
        Task {
            defer { Updates.shared.transfers -= 1 }
            do {
                let b = try await Task.detached { try Backup.read(url) }.value; defer { b.discard() }
                let when = b.saved.map { ", saved on \($0.says("MMMM d, yyyy 'at' h:mm a"))," } ?? ""
                let missing = b.missing == 0 ? "" : " \(b.missing == 1 ? "1 attached file is" : "\(b.missing) attached files are") not in it."
                guard ask("Replace everything with this backup?", "The backup\(when) has \(store.count(b.items.count)). It replaces the \(store.count(store.items.count)) here.\(missing) You can undo this.", ["Replace", "Cancel"]) == 0 else { return }
                store.show(.days); try store.restore(b)
            } catch { _ = ask("\u{201C}\(url.lastPathComponent)\u{201D} was not restored", error.localizedDescription, ["OK"]) }
        }
    }

    static func startAgain(_ store: Store) {
        switch ask("Start again from your sheet?", "This returns to the \(store.count(Store.imported.count)) from Google Sheets. Everything added, changed or finished since then is removed. You can undo this until you quit.", ["Start Again", "Cancel", "Back Up First\u{2026}"]) {
        case 0: store.show(.days); store.reset()
        case 2: backUp(store) { startAgain(store) }
        default: break
        }
    }
}
