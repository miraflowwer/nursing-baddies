import AppKit

// macOS puts an icon without a tile on a gray one, unless the icon is set on the app file itself.
// Zipping loses that, so the app does it once wherever it is installed. If it may not, AppIcon stays.
@MainActor func wearBow() {
    let app = Bundle.main.bundlePath
    guard !FileManager.default.fileExists(atPath: app + "/Icon\r"),
          let url = Bundle.main.url(forResource: "Bow", withExtension: "icns"), let bow = NSImage(contentsOf: url),
          NSWorkspace.shared.setIcon(bow, forFile: app) else { return }
    NSApp.applicationIconImage = bow
    // Without this the Dock goes on showing the tile it saw before, once the app is closed
    LSRegisterURL(Bundle.main.bundleURL as CFURL, true)
}
