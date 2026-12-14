import AppKit
import SwiftUI

/// Ported from: lib/core/widgets/app_search_field.dart
/// The app's search box: a magnifier, the hint, and a clear button once there is text. Esc clears the text;
/// on an empty box it passes through to the surrounding popover - unless `onEscape` is set, which Esc then calls whatever
/// the box holds (a find bar closes at the first Esc). ↑ / ↓ go to `onMove` (-1 / +1) when set.
public struct AppSearchField: View {
    @Environment(\.appTheme) private var theme
    @FocusState private var focused: Bool
    @Binding private var text: String
    private let hint: String
    private let onSubmit: (() -> Void)?
    private let onMove: ((Int) -> Void)?
    private let onEscape: (() -> Void)?
    private let height: CGFloat?
    private let autofocus: Bool

    public init(text: Binding<String>, hint: String, height: CGFloat? = nil, autofocus: Bool = false,
                onSubmit: (() -> Void)? = nil, onMove: ((Int) -> Void)? = nil, onEscape: (() -> Void)? = nil) {
        _text = text; self.hint = hint; self.height = height; self.autofocus = autofocus
        self.onSubmit = onSubmit; self.onMove = onMove; self.onEscape = onEscape
    }

    public var body: some View {
        HStack(spacing: theme.spacing.s6) {
            Image(systemName: "magnifyingglass").font(.system(size: theme.sizes.icon14)).foregroundStyle(theme.colors.tx3)
            TextField(hint, text: $text)
                .textFieldStyle(.plain).font(theme.typography.body).foregroundStyle(theme.colors.tx)
                .focused($focused).onSubmit { takeTypedText(); onSubmit?() }
                .onKeyPress(.escape) {
                    if let onEscape { onEscape(); return .handled }
                    return text.isEmpty ? .ignored : { text = ""; return .handled }()
                }
                .onKeyPress(.upArrow) { onMove.map { $0(-1); return .handled } ?? .ignored }
                .onKeyPress(.downArrow) { onMove.map { $0(1); return .handled } ?? .ignored }
            if !text.isEmpty {
                AppSmallButton(action: { text = "" }) {
                    Image(systemName: "xmark.circle.fill").font(.system(size: theme.sizes.icon14)).foregroundStyle(theme.colors.tx3)
                }
            }
        }
        .padding(.horizontal, theme.spacing.s10)
        .frame(height: height ?? theme.sizes.control32)
        .background(theme.colors.panel2, in: RoundedRectangle(cornerRadius: theme.radii.md))
        .overlay(RoundedRectangle(cornerRadius: theme.radii.md).stroke(focused ? theme.colors.accent : theme.colors.line, lineWidth: theme.borders.hairline))
        .onAppear { if autofocus { focused = true } }
    }

    /// Return can come before the last letters reached `text` (an input method still holding them): what the box shows
    /// is what is searched.
    private func takeTypedText() {
        guard focused, let editor = NSApp.keyWindow?.firstResponder as? NSText, editor.string != text else { return }
        text = editor.string
    }
}
