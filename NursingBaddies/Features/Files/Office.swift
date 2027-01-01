import SwiftUI
import PDFKit

// Lays out Word, Excel and PowerPoint files as pages, with the ONLYOFFICE converter inside the app. Nothing leaves the Mac.
enum Office {
    static let words: Set<String> = ["docx", "doc", "docm", "dotx", "odt", "rtf"], sheets: Set<String> = ["xlsx", "xls", "xlsm", "ods"], slides: Set<String> = ["pptx", "ppt", "pptm", "ppsx", "pps", "odp"]
    static func reads(_ u: URL) -> Bool { let e = u.pathExtension.lowercased(); return words.contains(e) || sheets.contains(e) || slides.contains(e) }

    // One part for a document or deck, one per sheet for a workbook
    struct Part: Codable { var name = ""; var file: String }
    struct Stuck: Error {}
    private static let engine = Bundle.main.resourceURL!.appending(path: "Engine")
    private static let shelf = URL.cachesDirectory.appending(path: "\(Bundle.main.bundleIdentifier ?? "NursingBaddies")/Office")
    private static let longest = 90.0, keepDays = 30.0, sheetWidth = 420, sheetHeight = 5000

    // Kept until the file changes, so opening it again is immediate
    static func pages(of file: URL) async throws -> [(name: String, pdf: URL)] {
        try await line.run(file)
    }
    // One at a time: the fonts are listed once, and two conversions never share a folder
    private actor Line {
        private var fonts = false
        func run(_ file: URL) throws -> [(name: String, pdf: URL)] {
            let fm = FileManager.default, changed = try file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate ?? .distantPast
            let done = shelf.appending(path: "\(file.deletingLastPathComponent().lastPathComponent)-\(Int(changed.timeIntervalSince1970))"), index = done.appending(path: "parts.json")
            func read() throws -> [(name: String, pdf: URL)] { try JSONDecoder().decode([Part].self, from: Data(contentsOf: index)).map { ($0.name, done.appending(path: $0.file)) } }
            if let ready = try? read() { return ready }
            if !fonts { try fm.createDirectory(at: shelf, withIntermediateDirectories: true); clear(); try listFonts(); fonts = true }
            let desk = shelf.appending(path: "desk-\(UUID().uuidString)"); try fm.createDirectory(at: desk.appending(path: "temp"), withIntermediateDirectories: true); defer { try? fm.removeItem(at: desk) }
            let parts = try convert(file, on: desk)
            try JSONEncoder().encode(parts).write(to: desk.appending(path: "parts.json"))
            // Only the pages are kept
            let keep = Set(parts.map(\.file) + ["parts.json"]); for n in try fm.contentsOfDirectory(atPath: desk.path) where !keep.contains(n) { try? fm.removeItem(at: desk.appending(path: n)) }
            try? fm.removeItem(at: done); try fm.moveItem(at: desk, to: done)
            return try read()
        }
    }
    private static let line = Line()
    private static func clear() {
        let old = Date().addingTimeInterval(-keepDays * 86400)
        for u in (try? FileManager.default.contentsOfDirectory(at: shelf, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
            let name = u.lastPathComponent
            if name.hasPrefix("desk-") || name.hasPrefix("fonts.tmp-") || name.hasPrefix("fonts.old-") || (name != "fonts" && ((try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate).map { $0 < old } ?? false)) {
                try? FileManager.default.removeItem(at: u)
            }
        }
    }
    private static var fontList: URL { shelf.appending(path: "fonts") }
    private static var fontTool: URL { engine.appending(path: "converter/fonts") }
    private static var fontFolders: [URL] {
        [engine.appending(path: "fonts"), URL(fileURLWithPath: "/System/Library/Fonts"), URL(fileURLWithPath: "/Library/Fonts"), FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Fonts")]
    }
    static func fontStamp(for folders: [URL], tool: URL? = nil) -> String {
        let fm = FileManager.default
        var lines: [String] = []
        func record(_ u: URL) {
            let p = u.path
            guard let attrs = try? fm.attributesOfItem(atPath: p) else { lines.append("\(p)|-"); return }
            let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
            let count = (try? fm.contentsOfDirectory(atPath: p).count) ?? -1
            lines.append("\(p)|\(Int(mtime))|\(count)")
        }
        for root in folders {
            record(root)
            guard let en = fm.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: []) else { continue }
            for case let u as URL in en {
                if (try? u.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true { record(u) }
            }
        }
        if let tool {
            let p = tool.path
            if let attrs = try? fm.attributesOfItem(atPath: p) {
                let size = (attrs[.size] as? NSNumber)?.intValue ?? -1
                let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
                lines.append("tool|\(p)|\(size)|\(Int(mtime))")
            } else {
                lines.append("tool|\(p)|-")
            }
        }
        return lines.sorted().joined(separator: "\n")
    }
    static func fontsReady(at dir: URL, stamp: String) -> Bool {
        let fm = FileManager.default, js = dir.appending(path: "AllFonts.js"), bin = dir.appending(path: "font_selection.bin"), mark = dir.appending(path: ".stamp")
        guard let saved = try? String(contentsOf: mark, encoding: .utf8), saved == stamp,
              let attrs = try? fm.attributesOfItem(atPath: js.path), (attrs[.size] as? NSNumber)?.intValue ?? 0 > 64,
              let binAttrs = try? fm.attributesOfItem(atPath: bin.path), (binAttrs[.size] as? NSNumber)?.intValue ?? 0 > 0,
              let h = try? FileHandle(forReadingFrom: js) else { return false }
        defer { try? h.close() }
        guard let head = try? h.read(upToCount: 128), let text = String(data: head, encoding: .utf8) else { return false }
        return text.contains("__all_fonts_js_version__")
    }
    static func listFonts(tool: URL = fontTool, bundledFonts: URL = engine.appending(path: "fonts"), folders: [URL] = fontFolders, shelf: URL = shelf, into target: URL = fontList) throws {
        let fm = FileManager.default, stamp = fontStamp(for: folders, tool: tool)
        if fontsReady(at: target, stamp: stamp) { return }
        let tmp = shelf.appending(path: "fonts.tmp-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }
        try run(tool, [bundledFonts.path, tmp.path], writing: tmp)
        let js = tmp.appending(path: "AllFonts.js")
        guard let attrs = try? fm.attributesOfItem(atPath: js.path), let size = (attrs[.size] as? NSNumber)?.intValue, size > 64 else { throw Stuck() }
        try stamp.write(to: tmp.appending(path: ".stamp"), atomically: true, encoding: .utf8)
        let old = shelf.appending(path: "fonts.old-\(UUID().uuidString)")
        if fm.fileExists(atPath: target.path) { try? fm.moveItem(at: target, to: old) }
        do { try fm.moveItem(at: tmp, to: target); try? fm.removeItem(at: old) }
        catch { if fm.fileExists(atPath: old.path) { try? fm.moveItem(at: old, to: target) }; throw error }
    }

    private static func convert(_ file: URL, on desk: URL) throws -> [Part] {
        let fm = FileManager.default, kind = file.pathExtension.lowercased(), isSheet = sheets.contains(kind), out = desk.appending(path: "all.pdf")
        // A plain name on the desk, so no file name can upset the converter
        let copy = desk.appending(path: "file.\(kind)"); try fm.copyItem(at: file, to: copy)
        var names: [String] = []; if isSheet { names = (try? Workbook.tidy(copy, on: desk)) ?? [] }
        func safe(_ s: String) -> String { s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;") }
        // Each sheet becomes one long page, the way it scrolls on screen, instead of being cut into sheets of paper
        let layout = "{\"spreadsheetLayout\":{\"ignorePrintArea\":true,\"orientation\":\"portrait\",\"fitToWidth\":1,\"fitToHeight\":0,\"scale\":100,\"headings\":false,\"gridLines\":false,\"pageSize\":{\"width\":\"\(sheetWidth)mm\",\"height\":\"\(sheetHeight)mm\"},\"margins\":{\"left\":\"5mm\",\"right\":\"5mm\",\"top\":\"5mm\",\"bottom\":\"5mm\"}}}"
        let order: [(String, String)] = [("m_sFileFrom", copy.path), ("m_sFileTo", out.path), ("m_nFormatTo", "513"), ("m_sFontDir", fontList.path), ("m_sAllFontsPath", fontList.appending(path: "AllFonts.js").path), ("m_sTempDir", desk.appending(path: "temp").path)] + (isSheet ? [("m_sJsonParams", layout)] : [])
        let task = desk.appending(path: "task.xml")
        try ("<?xml version=\"1.0\" encoding=\"utf-8\"?><TaskQueueDataConvert>" + order.map { "<\($0.0)>\(safe($0.1))</\($0.0)>" }.joined() + "</TaskQueueDataConvert>").write(to: task, atomically: true, encoding: .utf8)
        try run(engine.appending(path: "converter/x2t"), [task.path], writing: desk)
        guard let all = PDFDocument(url: out), all.pageCount > 0 else { throw Stuck() }
        try? fm.removeItem(at: copy)
        guard isSheet else { return [Part(file: "all.pdf")] }
        for i in 0..<all.pageCount { if let p = all.page(at: i) { trim(p) } }
        // Tabs only when every sheet is exactly one page, so a tab never names the wrong sheet
        guard names.count == all.pageCount, names.count > 1 else { guard all.write(to: desk.appending(path: "trimmed.pdf")) else { throw Stuck() }; return [Part(file: "trimmed.pdf")] }
        return try names.enumerated().map { i, n in
            let one = PDFDocument(); one.insert(all.page(at: i)!, at: 0); guard one.write(to: desk.appending(path: "\(i).pdf")) else { throw Stuck() }
            return Part(name: n, file: "\(i).pdf")
        }
    }
    // Cuts a long page down to what is on it
    static func bounds(in bytes: UnsafeBufferPointer<UInt8>, width w: Int, height h: Int) -> (left: Int, right: Int, top: Int, bottom: Int)? {
        guard let base = bytes.baseAddress, w > 0, h > 0 else { return nil }
        func rowHasInk(_ row: UnsafePointer<UInt8>) -> Bool {
            var x = 0
            while x + 8 <= w {
                if UnsafeRawPointer(row + x).loadUnaligned(as: UInt64.self) != 0xFFFFFFFFFFFFFFFF {
                    for i in 0..<8 where row[x + i] < 250 { return true }
                }
                x += 8
            }
            while x < w { if row[x] < 250 { return true }; x += 1 }
            return false
        }
        var top = -1, y = 0
        while y < h { if rowHasInk(base + y * w) { top = y; break }; y += 1 }
        guard top >= 0 else { return nil }
        var bottom = top; y = h - 1
        while y > top { if rowHasInk(base + y * w) { bottom = y; break }; y -= 1 }
        var left = w, right = -1; y = top
        while y <= bottom {
            let row = base + y * w
            var x = 0
            while x < left { if row[x] < 250 { left = x; break }; x += 1 }
            x = w - 1
            let stop = right + 1 > left ? right + 1 : left
            while x >= stop { if row[x] < 250 { right = x; break }; x -= 1 }
            if left == 0 && right == w - 1 { break }
            y += 1
        }
        return right >= 0 ? (left, right, top, bottom) : nil
    }
    private static func trim(_ p: PDFPage) {
        let box = p.bounds(for: .mediaBox), w = 420, scale = CGFloat(w) / box.width, h = Int(box.height * scale), pad: CGFloat = 12
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else { return }
        c.setFillColor(gray: 1, alpha: 1); c.fill(CGRect(x: 0, y: 0, width: w, height: h)); c.scaleBy(x: scale, y: scale); c.translateBy(x: -box.minX, y: -box.minY); p.draw(with: .mediaBox, to: c)
        guard let d = c.data?.assumingMemoryBound(to: UInt8.self) else { return }
        guard let b = bounds(in: UnsafeBufferPointer(start: d, count: w * h), width: w, height: h) else {
            p.setBounds(CGRect(x: box.minX, y: box.maxY - 200, width: box.width, height: 200), for: .cropBox); return
        }
        let r = CGRect(x: box.minX + CGFloat(b.left) / scale - pad, y: box.minY + CGFloat(h - 1 - b.bottom) / scale - pad, width: CGFloat(b.right - b.left + 1) / scale + pad * 2, height: CGFloat(b.bottom - b.top + 1) / scale + pad * 2)
        p.setBounds(r.intersection(box), for: .cropBox)
    }
    // A file from someone else is read with no network and no way to write outside its own folder
    private static func run(_ tool: URL, _ arguments: [String], writing folder: URL) throws {
        let desk = realpath(folder.path, nil).map { p in defer { free(p) }; return String(cString: p) } ?? folder.resolvingSymlinksInPath().path
        let p = Process(), rules = "(version 1)(allow default)(deny network*)(deny file-write*)(allow file-write* (subpath (param \"DESK\")) (subpath \"/dev\"))"
        p.executableURL = URL(fileURLWithPath: "/usr/bin/sandbox-exec"); p.arguments = ["-D", "DESK=\(desk)", "-p", rules, tool.path] + arguments
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        let ended = DispatchSemaphore(value: 0); p.terminationHandler = { _ in ended.signal() }; try p.run()
        if ended.wait(timeout: .now() + longest) == .timedOut { kill(p.processIdentifier, SIGKILL); throw Stuck() }
        if p.terminationStatus != 0 { throw Stuck() }
    }
}

struct OfficeView: View {
    let url: URL; @State private var parts: [(name: String, pdf: URL)] = []; @State private var at = 0; @State private var slow = false; @State private var stuck = false
    var body: some View {
        VStack(spacing: 0) {
            if stuck {
                QuickLook(url: url)
                Text("This is a simpler preview. The file could not be laid out exactly.").font(.system(size: 13)).foregroundStyle(Color.soft).padding(.vertical, 8)
            } else if parts.isEmpty {
                VStack(spacing: 10) { if slow { ProgressView().controlSize(.small); Text("Laying out the pages").font(.system(size: 14)).foregroundStyle(Color.soft) } }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Pages(url: parts[at].pdf).id(at)
                if parts.count > 1 { tabs.padding(.horizontal, 24).frame(height: 44) }
            }
        }
        .task {
            let wait = Task { try? await Task.sleep(for: .seconds(0.4)); if !Task.isCancelled { slow = true } }
            do { parts = try await Office.pages(of: url) } catch { stuck = true }; wait.cancel()
        }
    }
    @ViewBuilder var tabs: some View {
        HStack {
            if parts.count <= 5 { Names(label: "Sheets", names: parts.map(\.name), at: $at) }
            else { Picker("Sheet", selection: $at) { ForEach(parts.indices, id: \.self) { Text(parts[$0].name).tag($0) } }.labelsHidden().fixedSize() }
            Spacer()
        }
    }
}
