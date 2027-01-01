import Foundation

// A file or web page kept with an item. Files are copied into the app's own folder, so moving the original changes nothing.
struct Attachment: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var link: String?
    // The name comes from a file that may have been edited, so it may never lead out of its folder
    func place(in files: URL) -> URL? {
        guard link == nil, !name.isEmpty, name != ".", name != "..", !name.contains("/"), !name.contains("\0") else { return nil }
        return files.appending(path: id.uuidString).appending(path: name)
    }
    // The file itself, if it is there and is not a shortcut to somewhere else
    func file(in files: URL) -> URL? {
        guard let u = place(in: files), FileManager.default.fileExists(atPath: u.path) else { return nil }
        return u.resolvingSymlinksInPath().path.hasPrefix(files.resolvingSymlinksInPath().path + "/") ? u : nil
    }
    // Web addresses only. "moodle.example.edu" is read as https.
    static func web(_ text: String) -> URL? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !t.contains(where: \.isWhitespace), let u = URL(string: t.contains("://") ? t : "https://" + t), ["http", "https"].contains(u.scheme?.lowercased() ?? ""), let h = u.host(), h.contains("."), !h.hasPrefix("."), !h.hasSuffix(".") else { return nil }
        return u
    }
    // Shown until the page has told the app its title
    static func shortName(_ u: URL) -> String { let h = u.host() ?? "", p = u.path(percentEncoded: false); return (h.hasPrefix("www.") ? String(h.dropFirst(4)) : h) + (p == "/" ? "" : p) }
}

extension Store {
    func attachment(_ id: UUID?) -> Attachment? { id.flatMap { i in (batch + items).lazy.flatMap(\.files).first { $0.id == i } } }
    func file(_ a: Attachment) -> URL? { files.flatMap { a.file(in: $0) } }

    // Takes files and web pages, from the chooser, a drop or a pasted address
    func attach(_ urls: [URL], to id: UUID) {
        var new: [Attachment] = [], refused: [String] = []
        for u in urls {
            if !u.isFileURL {
                if let w = Attachment.web(u.absoluteString) { new.append(Attachment(name: Attachment.shortName(w), link: w.absoluteString)) } else { refused.append("\u{201C}\(u.absoluteString)\u{201D} is not a web address.") }
                continue
            }
            let a = Attachment(name: u.lastPathComponent), source = u.resolvingSymlinksInPath(), kind = try? source.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            if kind?.isDirectory == true, kind?.isPackage != true { refused.append("\u{201C}\(a.name)\u{201D} is a folder. Add the files inside it instead."); continue }
            guard let files, let to = a.place(in: files) else { refused.append("\u{201C}\(a.name)\u{201D} could not be copied."); continue }
            do {
                try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
                try FileManager.default.copyItem(at: source, to: to); new.append(a)
            } catch { try? FileManager.default.removeItem(at: to.deletingLastPathComponent()); refused.append("\u{201C}\(a.name)\u{201D} could not be copied. \(error.localizedDescription)") }
        }
        if !new.isEmpty { edit(id, new.count == 1 ? "Added \u{201C}\(new[0].name)\u{201D}" : "Added \(spelled(new.count)) files") { $0.files += new } }
        if !refused.isEmpty { notAdded = refused.joined(separator: "\n") }
    }
    // The copy stays on disk until the app next opens, so undo can bring it back
    func detach(_ a: Attachment, from id: UUID) { edit(id, "Removed \u{201C}\(a.name)\u{201D}") { $0.files.removeAll { $0.id == a.id } } }
    // A page's own title replaces its address
    func titled(_ id: UUID, _ title: String) {
        for i in batch.indices { if let n = batch[i].files.firstIndex(where: { $0.id == id }), let l = batch[i].files[n].link, let u = URL(string: l), batch[i].files[n].name == Attachment.shortName(u) { batch[i].files[n].name = title } }
        for i in items.indices { if let n = items[i].files.firstIndex(where: { $0.id == id }), let l = items[i].files[n].link, let u = URL(string: l), items[i].files[n].name == Attachment.shortName(u) { items[i].files[n].name = title } }
    }

    // Copies a backup's files in. One that differs from the file here gets a new place, so undo still finds the old one.
    func bringFiles(of b: Backup, for list: [Work]? = nil) throws -> [Work] {
        guard let files, let from = b.folder?.appending(path: "Files"), from.standardizedFileURL != files.standardizedFileURL else { return list ?? b.fullItems }
        var items = list ?? b.fullItems; let fm = FileManager.default
        for i in items.indices { for n in items[i].files.indices {
            guard let source = items[i].files[n].file(in: from) else { continue }
            if let here = file(items[i].files[n]) { if fm.contentsEqual(atPath: here.path, andPath: source.path) { continue }; items[i].files[n].id = UUID() }
            let to = items[i].files[n].place(in: files)!
            try fm.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true); try fm.copyItem(at: source, to: to)
        } }
        return items
    }
    // Clears copies no item uses. Skipped while an unreadable file is kept, because that file may still need them.
    func tidyFiles() {
        guard let files, let near = try? FileManager.default.contentsOfDirectory(atPath: files.deletingLastPathComponent().path), !near.contains(where: { $0.hasPrefix("Unreadable") }) else { return }
        let used = Set((items + batch).flatMap(\.files).map(\.id.uuidString))
        for n in (try? FileManager.default.contentsOfDirectory(atPath: files.path)) ?? [] where UUID(uuidString: n) != nil && !used.contains(n) { try? FileManager.default.removeItem(at: files.appending(path: n)) }
    }
}
