import Foundation

// Two things a sheet from Google needs before it is laid out. Only a copy is changed.
enum Workbook {
    // Returns the names of the sheets that will be shown, in order
    static func tidy(_ file: URL, on desk: URL) throws -> [String] {
        guard ["xlsx", "xlsm"].contains(file.pathExtension.lowercased()) else { return [] }
        let fm = FileManager.default, open = desk.appending(path: "book"); defer { try? fm.removeItem(at: open) }
        try fm.createDirectory(at: open, withIntermediateDirectories: true); try Backup.ditto(["-x", "-k", file.path, open.path])
        let sheets = open.appending(path: "xl/worksheets")
        for u in try fm.contentsOfDirectory(at: sheets, includingPropertiesForKeys: nil) where u.pathExtension == "xml" { try clean(String(contentsOf: u, encoding: .utf8)).write(to: u, atomically: true, encoding: .utf8) }
        let book = try XMLDocument(contentsOf: open.appending(path: "xl/workbook.xml"))
        try fm.removeItem(at: file); try Backup.ditto(["-c", "-k", "--norsrc", open.path, file.path])
        return try book.nodes(forXPath: "//*[local-name()='sheet']").compactMap { $0 as? XMLElement }.filter { ["visible", nil].contains($0.attribute(forName: "state")?.stringValue) }.compactMap { $0.attribute(forName: "name")?.stringValue }
    }
    private static let cellBoolRx = regex("<c\\b([^>]*?)\\st=\"b\"([^>]*)><v>([01])</v></c>")
    private static let cellRefRx = regex("r=\"[A-Z]+")
    private static let rowRx = regex("<row\\b[^>]*?(?:/>|>.*?</row>)")
    private static let nonEmptyRx = regex("<v>[^<]+</v>|<t[^>]*>[^<\u{2610}]+</t>")
    private static let colRx = regex("<col\\b[^>]*>")
    private static let widthRx = regex("\\bwidth=\"[0-9.]+")
    private static let minRx = regex("\\bmin=\"[0-9.]+")
    private static let maxRx = regex("\\bmax=\"[0-9.]+")

    // Google writes a checkbox as TRUE or FALSE, which a narrow column can only show as ####. Such cells become a ticked or empty box.
    // It also writes hundreds of ready rows under the last entry, and those are left out.
    static func clean(_ xml: String) -> String {
        let narrow = narrowColumns(xml), text = NSMutableString(string: xml), s = xml as NSString
        for m in cellBoolRx.matches(in: xml, range: NSRange(location: 0, length: s.length)).reversed() {
            let rest = s.substring(with: m.range(at: 1)) + s.substring(with: m.range(at: 2)), rs = rest as NSString
            guard let rm = cellRefRx.firstMatch(in: rest, range: NSRange(location: 0, length: rs.length)),
                  narrow.contains(number(rs.substring(with: NSRange(location: rm.range.location + 3, length: rm.range.length - 3)))) else { continue }
            text.replaceCharacters(in: m.range, with: "<c\(rest) t=\"inlineStr\"><is><t>\(s.substring(with: m.range(at: 3)) == "1" ? "\u{2611}" : "\u{2610}")</t></is></c>")
        }
        let now = text as String, rows = rowRx.matches(in: now, range: NSRange(location: 0, length: text.length))
        guard let last = rows.lastIndex(where: { nonEmptyRx.firstMatch(in: now, range: $0.range) != nil }), last + 1 < rows.count else { return now }
        text.deleteCharacters(in: NSRange(location: rows[last + 1].range.location, length: NSMaxRange(rows.last!.range) - rows[last + 1].range.location))
        return text as String
    }
    private static let wordWidth = 7.0
    private static func narrowColumns(_ xml: String) -> Set<Int> {
        let s = xml as NSString; var found: Set<Int> = []
        for m in colRx.matches(in: xml, range: NSRange(location: 0, length: s.length)) {
            let t = s.substring(with: m.range), ts = t as NSString, full = NSRange(location: 0, length: ts.length)
            func value(_ rx: NSRegularExpression, drop: Int) -> Double? {
                rx.firstMatch(in: t, range: full).flatMap { Double(ts.substring(with: NSRange(location: $0.range.location + drop, length: $0.range.length - drop))) }
            }
            if let w = value(widthRx, drop: 7), w < wordWidth, let a = value(minRx, drop: 5), let b = value(maxRx, drop: 5), a <= b, b <= 16384 { found.formUnion(Int(a)...Int(b)) }
        }
        return found
    }
    private static func number<S: StringProtocol>(_ letters: S) -> Int { letters.unicodeScalars.reduce(0) { $0 * 26 + Int($1.value) - 64 } }
    private static func regex(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: .dotMatchesLineSeparators) }
}
