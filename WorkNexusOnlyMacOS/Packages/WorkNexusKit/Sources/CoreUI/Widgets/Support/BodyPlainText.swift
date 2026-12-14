import Foundation

/// Not in the Flutter app.
/// The blocks of a body as plain text, one block a line: what "copy" puts on the clipboard for a comment written in a
/// rich-text editor. Lists keep their markers and indents, quotes a "> ", a table its cells apart by tabs; a picture is
/// its address.
public enum BodyPlainText {
    public static func of(_ blocks: [BodyBlock]) -> String {
        lines(blocks, indent: "").joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func lines(_ blocks: [BodyBlock], indent: String) -> [String] {
        blocks.flatMap { block -> [String] in
            switch block {
            case .text(let text, _): return [indent + String(text.characters)]
            case .image(let url, let alt, _): return [indent + (alt.isEmpty ? url : "\(alt) (\(url))")]
            case .code(let code): return code.components(separatedBy: "\n").map { indent + $0 }
            case .quote(let inner): return lines(inner, indent: indent + "> ")
            case .rule: return [indent + "---"]
            case .table(let rows):
                return rows.map { row in indent + row.map { lines($0.blocks, indent: "").joined(separator: " ") }.joined(separator: "\t") }
            case .list(let ordered, let start, let items):
                return items.enumerated().flatMap { i, item -> [String] in
                    let marker = ordered ? "\(start + i). " : "• "
                    let rest = String(repeating: " ", count: marker.count)
                    // The first line of an item carries its marker; its other lines (and nested lists) sit under the text.
                    return lines(item, indent: "").enumerated().map { n, line in indent + (n == 0 ? marker : rest) + line }
                }
            }
        }
    }
}
