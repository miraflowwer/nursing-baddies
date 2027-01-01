import SwiftUI
import Quartz
import WebKit

extension Store {
    // What opens it outside this app, by name
    func outside(_ a: Attachment) -> (name: String, open: () -> Void)? {
        guard let u = a.link.flatMap(Attachment.web) ?? file(a), let app = u.isFileURL && Office.reads(u) ? editor(u) : NSWorkspace.shared.urlForApplication(toOpen: u) else { return nil }
        return (FileManager.default.displayName(atPath: app.path).replacingOccurrences(of: ".app", with: ""), { NSWorkspace.shared.open([u], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration()) })
    }
    // Any app may claim Office files on a Mac, so only ones that can really edit them are offered, her default first
    private func editor(_ u: URL) -> URL? {
        let e = u.pathExtension.lowercased(), own = Office.words.contains(e) ? ["com.microsoft.Word", "com.apple.iWork.Pages", "com.apple.Pages"] : Office.sheets.contains(e) ? ["com.microsoft.Excel", "com.apple.iWork.Numbers", "com.apple.Numbers"] : ["com.microsoft.Powerpoint", "com.apple.iWork.Keynote", "com.apple.Keynote"]
        let known = [own[0], "asc.onlyoffice.ONLYOFFICE", "org.libreoffice.script"] + own.dropFirst(), usual = NSWorkspace.shared.urlForApplication(toOpen: u)
        if let usual, let id = Bundle(url: usual)?.bundleIdentifier, known.contains(where: { $0.caseInsensitiveCompare(id) == .orderedSame }) { return usual }
        return known.lazy.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first
    }
    func showInFinder(_ a: Attachment) { if let u = file(a) { NSWorkspace.shared.activateFileViewerSelecting([u]) } }
}

// The files of an open deadline, by name
struct FileList: View {
    @Environment(Store.self) var store; let w: Work; @Binding var linking: Bool
    @State private var text = ""; @State private var refused = false; @FocusState private var typing: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(w.files) { FileRow(a: $0, owner: w.id) }
            if linking {
                TextField("Web address", text: $text, prompt: Text("Paste a web address, then press Return").foregroundStyle(Color.soft)).textFieldStyle(.plain).foregroundStyle(Color.ink).tint(.caret).focused($typing)
                    .onSubmit(add).onExitCommand(perform: close).onChange(of: text) { refused = false }.onAppear { typing = true }.frame(height: Grid.step)
                if refused { Text("That is not a web address. One looks like \u{201C}classroom.google.com\u{201D}.").foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true) }
            }
        }.font(.system(size: Grid.small))
    }
    func add() {
        if text.isEmpty { return close() }
        guard let u = Attachment.web(text) else { refused = true; AccessibilityNotification.Announcement("That is not a web address.").post(); return }
        store.attach([u], to: w.id); close()
    }
    func close() { linking = false; text = ""; refused = false }
    static func choose(for w: Work, in store: Store) {
        let p = NSOpenPanel(); p.allowsMultipleSelection = true; p.message = "Choose files to keep with \u{201C}\(w.heading)\u{201D}"; p.prompt = "Add"
        if p.runModal() == .OK { store.attach(p.urls, to: w.id) }
    }
}

struct FileRow: View {
    @Environment(Store.self) var store; let a: Attachment, owner: UUID; @State private var hover = false
    var body: some View {
        let gone = a.link == nil && store.file(a) == nil
        HStack(spacing: 0) {
            Button { withAnimation(Motion.fade) { store.viewing = a.id } } label: { Text(gone ? "\(a.name) (missing)" : a.name).lineLimit(1).truncationMode(.middle).foregroundStyle(gone ? Color.soft : .ink).underline(!gone, color: hover ? .ink : .line).contentShape(Rectangle()) }
                .buttonStyle(.plain).disabled(gone).help(a.link ?? a.name).accessibilityLabel(gone ? "\(a.name), missing" : "Open \(a.name)")
            // Kept in place while hidden, so nothing shifts under the pointer
            Spacer(minLength: 16); Button("Remove") { store.detach(a, from: owner) }.accessibilityLabel("Remove \(a.name)").buttonStyle(Quiet()).opacity(hover ? 1 : 0).fixedSize()
        }
        .frame(height: Grid.step).contentShape(Rectangle()).onHover { h in withAnimation(Motion.fade) { hover = h } }
        .contextMenu {
            if !gone { Button("Open") { store.viewing = a.id } }
            if let o = store.outside(a) { Button("Open in \(o.name)", action: o.open) }
            if a.link == nil, !gone { Button("Show in Finder") { store.showInFinder(a) } }
            if let l = a.link { Button("Copy Link") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(l, forType: .string) } }
            Divider(); Button("Remove", role: .destructive) { store.detach(a, from: owner) }
        }
    }
}

// Covers the sheet while a file is open. The sheet under it keeps its place.
struct Viewer: View {
    @Environment(Store.self) var store; let a: Attachment, grid: Grid; @State private var failed: String?; @State private var again = 0
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 26) {
                Text(a.name).foregroundStyle(Color.ink).lineLimit(1).truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading).help(a.link ?? a.name)
                if store.file(a) != nil { Button("Show in Finder") { store.showInFinder(a) } }
                if let o = store.outside(a) { Button("Open in \(o.name)", action: o.open) }
                Button("Back") { store.back() }.keyboardShortcut(.cancelAction).help("Back (Esc)")
            }.font(.system(size: 14)).buttonStyle(Quiet()).padding(.leading, max(grid.left, Grid.lights)).padding(.trailing, grid.left).frame(height: Grid.bar)
            .background { Color.page.gesture(WindowDragGesture()) }
            if let link = a.link {
                if let failed { nothing("This page did not open", failed, retry: true) }
                else if let u = Attachment.web(link) { PageView(url: u, failed: $failed) { store.titled(a.id, $0) }.id(again) }
                else { nothing("This page did not open", "The address is not a web address.") }
            }
            else if let u = store.file(a) { if u.pathExtension.lowercased() == "pdf" { Pages(url: u) } else if Office.reads(u) { OfficeView(url: u) } else { QuickLook(url: u) } }
            else { nothing("This file is missing", "It is no longer in the app\u{2019}s folder. Add it to the deadline again.") }
        }.background(Color.page)
    }
    func nothing(_ title: String, _ text: String, retry: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: Grid.head)).tracking(Ruler.tracking(Grid.head)).foregroundStyle(Color.ink)
            Text(text).font(.system(size: Grid.folded)).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
            if retry { Button("Try again") { failed = nil; again += 1 }.font(.system(size: 15)).buttonStyle(Quiet(strong: true)).padding(.top, 6) }
        }.frame(maxWidth: 520, alignment: .leading).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// A few names in a row, the chosen one dark. A document's sheets use it.
struct Names: View {
    let label: String, names: [String]; @Binding var at: Int
    var body: some View {
        HStack(spacing: 24) { ForEach(names.indices, id: \.self) { i in Button(names[i]) { withAnimation(Motion.fade) { at = i } }.buttonStyle(Quiet(current: at == i)).lineLimit(1).accessibilityAddTraits(at == i ? .isSelected : []) } }.font(.system(size: 14)).accessibilityElement(children: .contain).accessibilityLabel(label)
    }
}

// Quick Look draws a PDF blank when it sits inside a window, so PDFs use the system's PDF view
struct Pages: NSViewRepresentable {
    let url: URL
    func makeNSView(context: Context) -> PDFView { let v = Fitted(); v.autoScales = true; v.backgroundColor = NSColor(Color.page); v.document = PDFDocument(url: url); DispatchQueue.main.async { v.window?.makeFirstResponder(v) }; return v }
    func updateNSView(_ v: PDFView, context: Context) {}
    // PDFKit draws in the background and may not be done when its view goes, so the document stays a little longer
    static func dismantleNSView(_ v: PDFView, coordinator: ()) { let d = v.document; DispatchQueue.main.asyncAfter(deadline: .now() + 2) { withExtendedLifetime(d) {} } }
}

// Fills the width, but never blows a page up past easy reading in a wide window
final class Fitted: PDFView {
    static let largest: CGFloat = 1.5; private var width: CGFloat = 0
    override func layout() {
        super.layout(); guard bounds.width != width, bounds.width > 0 else { return }
        width = bounds.width; let fit = scaleFactorForSizeToFit; if fit > Fitted.largest { scaleFactor = Fitted.largest } else { autoScales = true }
    }
}

// The system's own preview, the one Finder shows for the space bar
struct QuickLook: NSViewRepresentable {
    let url: URL
    func makeNSView(context: Context) -> QLPreviewView { let v = QLPreviewView(frame: .zero, style: .normal)!; v.shouldCloseWithWindow = false; v.previewItem = url as NSURL; return v }
    func updateNSView(_ v: QLPreviewView, context: Context) { if (v.previewItem as? NSURL) != url as NSURL { v.previewItem = url as NSURL } }
    static func dismantleNSView(_ v: QLPreviewView, coordinator: ()) { v.close() }
}

struct PageView: NSViewRepresentable {
    let url: URL; @Binding var failed: String?; let titled: (String) -> Void
    func makeCoordinator() -> Guide { Guide(self) }
    func makeNSView(context: Context) -> WKWebView {
        let v = WKWebView(); v.navigationDelegate = context.coordinator; v.uiDelegate = context.coordinator; v.allowsBackForwardNavigationGestures = true
        context.coordinator.watch(v); v.load(URLRequest(url: url)); DispatchQueue.main.async { v.window?.makeFirstResponder(v) }; return v
    }
    func updateNSView(_ v: WKWebView, context: Context) { context.coordinator.page = self }

    final class Guide: NSObject, WKNavigationDelegate, WKUIDelegate {
        var page: PageView; init(_ p: PageView) { page = p }
        // A sign-in page on another site does not name the link
        private var title: NSKeyValueObservation?
        func watch(_ v: WKWebView) { title = v.observe(\.title) { [weak self] v, _ in MainActor.assumeIsolated { self?.name(v) } } }
        func name(_ v: WKWebView) { if let t = v.title?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty, v.url?.host() == page.url.host() { page.titled(t) } }
        func webView(_ v: WKWebView, didFailProvisionalNavigation _: WKNavigation!, withError e: Error) {
            // Stopping one page to load the next, or handing a download over, is not a failure
            let n = e as NSError; if n.code == NSURLErrorCancelled || (n.domain == "WebKitErrorDomain" && n.code == 102) { return }
            page.failed = n.code == NSURLErrorNotConnectedToInternet ? "Your Mac is offline. Web pages need the internet; everything else here works without it." : n.localizedDescription
        }
        // Pages may move around the web, but may not open other apps or files
        func webView(_ v: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler done: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
            done(a.targetFrame?.isMainFrame == false || ["http", "https", "about", "blob"].contains(a.request.url?.scheme?.lowercased() ?? "") ? .allow : .cancel)
        }
        // A download goes to her browser, which knows where to put it
        func webView(_ v: WKWebView, decidePolicyFor r: WKNavigationResponse, decisionHandler done: @escaping @MainActor (WKNavigationResponsePolicy) -> Void) {
            if !r.canShowMIMEType, r.isForMainFrame, let u = r.response.url, Attachment.web(u.absoluteString) != nil { NSWorkspace.shared.open(u); done(.cancel) } else { done(.allow) }
        }
        // Links meant for a new window stay in this one
        func webView(_ v: WKWebView, createWebViewWith _: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures _: WKWindowFeatures) -> WKWebView? { if a.targetFrame == nil { v.load(a.request) }; return nil }
    }
}
