import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Ported from: lib/core/widgets/rich_text_editor.dart
/// Uploads an image put into the editor (picked or pasted) and returns the URL to show it at, or nil when it
/// could not be uploaded.
public typealias EditorImageUploader = @Sendable (Data, String) async -> String?

/// A rich-text editor with the formatting ZenTao's web editor offers — headings, bold / italic / underline /
/// strike, colours, lists, quotes, code, links, alignment, indent and images — reading and writing HTML through
/// `controller` (read `controller.html` when saving). `imageLoader` loads an image's bytes (authenticated) to show
/// it in the editor; `onUploadImage` uploads a picked or pasted image (images cannot be added without it).
/// Clipboard access defaults to the system pasteboard unless the controller was given its own.
public struct RichTextEditor: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.toasts) private var toasts
    @State private var commands = RichEditorCommands()
    @State private var uploading = false
    @State private var reloadToken = 0
    /// How tall the text is, for an editor that grows with it.
    @State private var textHeight: CGFloat = 0
    let controller: HtmlEditingController
    let imageLoader: ImageBytesLoader?
    let onUploadImage: EditorImageUploader?
    let onDropFiles: (([DroppedFile]) -> Void)?
    let minHeight: CGFloat
    let maxHeight: CGFloat?
    let imageMaxHeight: CGFloat?
    let placeholder: String?

    /// - Parameters:
    ///   - onDropFiles: takes files dropped onto the editor that it cannot show inline (anything but an image, or every
    ///     file without `onUploadImage`), and those picked with the toolbar's paperclip; dropping is off when both are nil.
    ///   - maxHeight: given, the editor is as tall as its text, from `minHeight` up to this, and scrolls beyond; nil
    ///     leaves it `minHeight` tall, or as tall as the room it is given.
    ///   - imageMaxHeight: pictures show no taller than this (what is sent is the picture as it is). For a small box,
    ///     where a screenshot at full width leaves no line of the text in view.
    public init(controller: HtmlEditingController, imageLoader: ImageBytesLoader? = nil, onUploadImage: EditorImageUploader? = nil,
                onDropFiles: (([DroppedFile]) -> Void)? = nil, minHeight: CGFloat = 220, maxHeight: CGFloat? = nil,
                imageMaxHeight: CGFloat? = nil, placeholder: String? = nil) {
        self.controller = controller; self.imageLoader = imageLoader; self.onUploadImage = onUploadImage
        self.onDropFiles = onDropFiles; self.minHeight = minHeight; self.maxHeight = maxHeight
        self.imageMaxHeight = imageMaxHeight; self.placeholder = placeholder
        if controller.readImage == nil { controller.readImage = { readClipboardImage() } }
        if controller.readClipboardText == nil { controller.readClipboardText = { NSPasteboard.general.string(forType: .string) } }
    }

    public var body: some View {
        FileDropTarget(hint: appString("dropFilesToInsert", "Drop images to insert, other files to attach"),
                       enabled: onUploadImage != nil || onDropFiles != nil, onDrop: drop) { editor }
    }

    private var editor: some View {
        VStack(spacing: 0) {
            RichEditorToolbar(commands: commands, canInsertImage: onUploadImage != nil, uploading: uploading, onPickImage: pickImage,
                              onAttach: onDropFiles == nil ? nil : pickFiles)
            Divider().overlay(theme.colors.line)
            RichEditorSurface(controller: controller, commands: commands, theme: theme, imageLoader: imageLoader,
                              reloadToken: reloadToken, placeholder: placeholder, imageMaxHeight: imageMaxHeight,
                              onHeight: maxHeight == nil ? nil : { textHeight = $0 },
                              onFiles: onUploadImage != nil || onDropFiles != nil
                                  ? { files in Task { await drop(files.map { DroppedFile(name: $0.name, bytes: $0.data) }) } } : nil)
                .frame(minHeight: maxHeight == nil ? minHeight : nil)
                .frame(height: maxHeight.map { min(max(textHeight, minHeight), $0) })
        }
        .background(theme.colors.panel2, in: RoundedRectangle(cornerRadius: theme.radii.md))
        .overlay(RoundedRectangle(cornerRadius: theme.radii.md).stroke(theme.colors.line, lineWidth: theme.borders.hairline))
        .clipShape(RoundedRectangle(cornerRadius: theme.radii.md))
        .onAppear { installPasteUpload(); controller.onExternalChange = { reloadToken += 1 } }
    }

    private func installPasteUpload() {
        guard onUploadImage != nil else { return }
        controller.onImagePaste = { bytes in await upload(bytes, "pasted-\(Int(Date().timeIntervalSince1970 * 1000)).png") }
    }

    private func upload(_ bytes: Data, _ name: String) async -> String? {
        guard let upload = onUploadImage else { return nil }
        uploading = true
        let url = await upload(bytes, name)
        uploading = false
        if url == nil { toasts?.show(appString("imageUploadFailed", "Couldn't upload the image"), kind: .error) }
        return url
    }

    private func pickImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .gif, .webP, .bmp]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        let picked = panel.urls
        Task {
            for image in await DroppedFiles.read(picked) ?? [] { await insertImage(image.bytes, image.name) }
        }
    }

    /// Files picked to go with the text. All of them are attached, a picture too: the picture button is what puts
    /// one into the text.
    private func pickFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK else { return }
        let picked = panel.urls
        Task {
            guard let files = await DroppedFiles.read(picked) else {
                toasts?.show(appString("dropFilesFailed", "Couldn't read the dropped files"), kind: .error)
                return
            }
            if !files.isEmpty { onDropFiles?(files) }
        }
    }

    /// Uploads an image and puts it at the caret.
    private func insertImage(_ data: Data, _ name: String) async {
        guard let url = await upload(data, name) else { return }
        controller.document.insertImage(url, at: max(controller.selectionEnd, 0))
        controller.selectionEnd += 1
        reloadToken += 1
    }

    /// Images go inline (when they can be uploaded); the rest to `onDropFiles`.
    private func drop(_ files: [DroppedFile]) async {
        let canUpload = onUploadImage != nil
        let split = DroppedFiles.split(files)
        let others = split.others + (canUpload ? [] : split.images)
        if !others.isEmpty { onDropFiles?(others) }
        guard canUpload else { return }
        for image in split.images { await insertImage(image.bytes, image.name) }
    }
}
