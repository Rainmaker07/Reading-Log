import Foundation

/// A table with a header row, as spreadsheets and book sites export it.
struct CSV {
    /// Each row by column name, in small letters.
    let rows: [[String: String]]
    let columns: Set<String>

    init(_ text: String) {
        var lines = Self.split(text)
        let header = lines.isEmpty ? [] : lines.removeFirst().map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        columns = Set(header)
        rows = lines.filter { $0.contains { !$0.isEmpty } }.map { line in
            Dictionary(zip(header, line), uniquingKeysWith: { first, _ in first })
        }
    }

    /// Quoted fields may hold commas, line breaks and doubled quotes.
    static func split(_ text: String) -> [[String]] {
        var lines: [[String]] = [], line: [String] = []
        var field = String.UnicodeScalarView()
        var isQuoted = false
        var scalars = Array(text.unicodeScalars)[...]
        if scalars.first == "\u{FEFF}" { scalars.removeFirst() }
        func endField() { line.append(String(field)); field = .init() }
        while let c = scalars.popFirst() {
            if isQuoted {
                if c != "\"" { field.append(c) }
                else if scalars.first == "\"" { field.append(c); scalars.removeFirst() }
                else { isQuoted = false }
                continue
            }
            switch c {
            case "\"" where field.isEmpty: isQuoted = true
            case ",": endField()
            case "\r": continue
            case "\n": endField(); lines.append(line); line = []
            default: field.append(c)
            }
        }
        if !field.isEmpty || !line.isEmpty { endField(); lines.append(line) }
        return lines
    }
}
