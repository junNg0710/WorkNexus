import Foundation

/// What a tab's menu puts on the clipboard.
enum MiniAppTabCopy {
    /// `[title](url)`. Brackets in the title are escaped, so that a "[Fix] …" title stays one link; so are parentheses in
    /// the address, which would end it early. An untitled page is named by its address.
    static func markdownLink(title: String, url: String) -> String {
        var name = title.isEmpty ? url : title
        for mark in ["\\", "[", "]"] { name = name.replacingOccurrences(of: mark, with: "\\" + mark) }
        let address = url.replacingOccurrences(of: "(", with: "%28").replacingOccurrences(of: ")", with: "%29")
        return "[\(name)](\(address))"
    }
}
