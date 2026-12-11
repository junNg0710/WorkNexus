import AppKit
import SwiftUI

/// Ported from: lib/core/widgets/rich_text_editor.dart (editor surface)
/// The `NSTextView` itself, kept in sync with the controller's `RichDocument`.
struct RichEditorSurface: NSViewRepresentable {
    let controller: HtmlEditingController
    let commands: RichEditorCommands
    let theme: AppTheme
    let imageLoader: ImageBytesLoader?
    let reloadToken: Int
    let placeholder: String?
    /// Pictures show no taller than this (nil: as wide as the text allows, whatever their height).
    var imageMaxHeight: CGFloat?
    /// Told how tall the text is, whenever that changes (nil: nobody asks).
    var onHeight: ((CGFloat) -> Void)?
    /// Files dragged onto the text or pasted (images inline, the rest attached); nil leaves them to the text view.
    var onFiles: (([ClipboardAttachment]) -> Void)?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    private var style: RichStyle {
        RichStyle(family: theme.typography.family, size: 14, ink: NSColor(theme.colors.tx), accent: NSColor(theme.colors.accent),
                  codeBackground: NSColor(theme.colors.tx).withAlphaComponent(0.08), quoteBar: NSColor(theme.colors.line2))
    }

    func makeNSView(context: Context) -> NSScrollView {
        let storage = NSTextStorage()
        let layout = RichLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layout.addTextContainer(container)
        let tv = RichNSTextView(frame: .zero, textContainer: container)
        tv.isRichText = true; tv.allowsUndo = true; tv.drawsBackground = false
        tv.isVerticallyResizable = true; tv.isHorizontallyResizable = false; tv.autoresizingMask = [.width]
        // Made with no frame, a text view may grow to no height at all: it stayed as tall as the editor shows, and what
        // was written past that (anything under a screenshot) could not be scrolled to.
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.textContainerInset = NSSize(width: 10, height: 10)
        tv.isAutomaticQuoteSubstitutionEnabled = false; tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticLinkDetectionEnabled = false; tv.isAutomaticTextReplacementEnabled = false
        tv.delegate = context.coordinator
        let scroll = EditorScrollView()
        scroll.documentView = tv; scroll.hasVerticalScroller = true; scroll.drawsBackground = false
        context.coordinator.attach(tv, layout: layout)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        if onFiles == nil { context.coordinator.textView?.onFiles = nil }
        context.coordinator.applyTheme()
        if context.coordinator.loadedToken != reloadToken { context.coordinator.reload() }
        context.coordinator.measure(later: true)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: RichEditorSurface
        weak var textView: RichNSTextView?
        weak var layout: RichLayoutManager?
        var loadedToken: Int
        private var reloading = false
        /// The height last told to `onHeight`.
        private var told: CGFloat = -1

        init(_ p: RichEditorSurface) { parent = p; loadedToken = p.reloadToken }

        func attach(_ tv: RichNSTextView, layout: RichLayoutManager) {
            textView = tv; self.layout = layout
            tv.onPasteImage = { [weak self] in await self?.pasteImage() ?? false }
            tv.onFiles = { [weak self] files in
                guard let self else { return }
                // An image goes where the caret is.
                self.syncFromView()
                self.parent.onFiles?(files)
            }
            parent.commands.textView = tv
            // A narrower editor wraps its text onto more lines.
            tv.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(resized), name: NSView.frameDidChangeNotification, object: tv)
            applyTheme()
            reload()
        }

        @objc private func resized() { measure(later: true) }

        /// Tells `onHeight` how tall the text is, when that changed. `later`: not now, for a call from inside an update
        /// or a layout of the view, where the owner's state may not be set.
        func measure(later: Bool) {
            guard let report = parent.onHeight, let tv = textView, let lm = tv.layoutManager, let box = tv.textContainer,
                  tv.bounds.width > 1 else { return }
            lm.ensureLayout(for: box)
            let height = (lm.usedRect(for: box).height + tv.textContainerInset.height * 2).rounded(.up)
            guard abs(height - told) > 0.5 else { return }
            told = height
            if later { DispatchQueue.main.async { report(height) } } else { report(height) }
        }

        func applyTheme() {
            guard let tv = textView else { return }
            let s = parent.style
            layout?.style = s
            parent.commands.style = s
            tv.insertionPointColor = s.accent
            tv.placeholder = parent.placeholder
            tv.placeholderColor = NSColor(parent.theme.colors.tx3)
            tv.typingAttributes = RichAttributedBridge.attributes(inline: parent.commands.activeInline, block: parent.commands.activeBlock, style: s)
        }

        /// Replaces the view's text with the controller's document, keeping the caret.
        func reload() {
            guard let tv = textView, let storage = tv.textStorage else { return }
            loadedToken = parent.reloadToken
            let caret = tv.selectedRange().location
            reloading = true
            let text = RichAttributedBridge.attributedString(from: parent.controller.document, style: parent.style) { inline in
                RichImageAttachment(url: inline.image ?? "", width: inline.imageWidth.flatMap(Double.init))
            }
            storage.setAttributedString(text)
            tv.setSelectedRange(NSRange(location: min(caret, storage.length), length: 0))
            reloading = false
            loadImages()
            measure(later: true)
        }

        private func loadImages() {
            guard let tv = textView, let storage = tv.textStorage, let loader = parent.imageLoader else { return }
            storage.enumerateAttribute(.attachment, in: NSRange(location: 0, length: storage.length)) { value, _, _ in
                guard let att = value as? RichImageAttachment, !att.url.isEmpty, att.image == nil || att.isPlaceholder else { return }
                let url = att.url
                Task { @MainActor [weak self, weak att] in
                    guard let data = await loader(url), let img = NSImage(data: data), let att else { return }
                    let maxW = max((self?.textView?.bounds.width ?? 400) - 40, 80)
                    att.display(img, width: att.requestedWidth.map { CGFloat($0) }, maxWidth: maxW, maxHeight: self?.parent.imageMaxHeight)
                    if let tv = self?.textView, let lm = tv.layoutManager { lm.invalidateLayout(forCharacterRange: NSRange(location: 0, length: tv.textStorage?.length ?? 0), actualCharacterRange: nil); tv.needsDisplay = true }
                    self?.measure(later: false)
                }
            }
        }

        private func pasteImage() async -> Bool {
            syncFromView()
            let pasted = await parent.controller.pasteClipboardImage()
            if pasted { parent.controller.selectionEnd = textView?.selectedRange().upperBound ?? 0; loadedToken = -1; reload() }
            return pasted
        }

        func syncFromView() {
            guard let storage = textView?.textStorage, !reloading else { return }
            parent.controller.document = RichAttributedBridge.document(from: storage)
            parent.controller.selectionEnd = textView?.selectedRange().upperBound ?? 0
        }

        func textDidChange(_ notification: Notification) { syncFromView(); parent.commands.refresh(); measure(later: false) }
        func textViewDidChangeSelection(_ notification: Notification) {
            parent.controller.selectionEnd = textView?.selectedRange().upperBound ?? 0
            parent.commands.refresh()
        }
        /// Clicking a link while editing must not navigate away.
        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool { true }
    }
}

/// An inline image in the editor: shows a placeholder until its bytes arrive.
final class RichImageAttachment: NSTextAttachment {
    let url: String
    let requestedWidth: Double?
    private(set) var isPlaceholder = true

    init(url: String, width: Double?) {
        self.url = url; requestedWidth = width
        super.init(data: nil, ofType: nil)
        image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)
        bounds = CGRect(x: 0, y: 0, width: 120, height: 80)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Shows the loaded picture at `width` (or its natural size), no wider than `maxWidth` nor taller than `maxHeight`.
    func display(_ img: NSImage, width: CGFloat?, maxWidth: CGFloat, maxHeight: CGFloat? = nil) {
        image = img; isPlaceholder = false
        bounds = CGRect(origin: .zero, size: Self.fitted(img.size, width: width, maxWidth: maxWidth, maxHeight: maxHeight))
    }

    /// The size a picture of `natural` size shows at: `width` wide (its own width without one), then brought within
    /// `maxWidth` and `maxHeight`, keeping its shape.
    static func fitted(_ natural: CGSize, width: CGFloat?, maxWidth: CGFloat, maxHeight: CGFloat?) -> CGSize {
        var w = min(width ?? natural.width, maxWidth)
        var h = natural.width > 0 ? natural.height * w / natural.width : natural.height
        if let maxHeight, h > maxHeight, h > 0 { w = (w * maxHeight / h).rounded(); h = maxHeight }
        return CGSize(width: w, height: h)
    }
}

/// The editor's scroll view. With all of its text in view it has nothing to scroll, and hands the wheel on to what
/// lies around it: the page would otherwise stop scrolling wherever the pointer comes over an editor.
final class EditorScrollView: NSScrollView {
    override class var isCompatibleWithResponsiveScrolling: Bool { true }

    private var showsAll: Bool { (documentView?.frame.height ?? 0) <= contentView.bounds.height + 0.5 }

    override func scrollWheel(with event: NSEvent) {
        if showsAll, let next = nextResponder { next.scrollWheel(with: event) } else { super.scrollWheel(with: event) }
    }
}
