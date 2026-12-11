import CoreDomain
import CoreUI
import SwiftUI

/// Ported from: lib/shared/detail/presentation/widgets/comment_composer.dart
/// Write-a-comment box under the timeline: the rich-text editor for ZenTao (HTML in, images uploaded through the
/// `DetailExtensions.uploadImage` hook), a plain text field for the Git providers. Posting goes through the
/// provider; on success the box clears and the DB stream shows the comment, on failure a toast.
///
/// The ZenTao box grows with what is written and shows a picture small, so that a screenshot dropped in leaves the
/// text in view; files dropped in or picked with its paperclip go with the comment (not in Flutter's composer).
public struct CommentComposer: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.toasts) private var toasts
    let controller: DetailController; let ticket: Ticket; let model: TicketDetailModel
    @State private var text = ""
    @State private var html = HtmlEditingController()
    @State private var editorId = UUID()
    @State private var posting = false
    /// Files to send with the comment (ZenTao only).
    @State private var files: [DraftFile] = []
    /// The files-upload id of this composer; a new one after each posted comment.
    @State private var uid = String(Int(Date().timeIntervalSince1970 * 1_000_000), radix: 16)

    public init(controller: DetailController, ticket: Ticket, model: TicketDetailModel) {
        self.controller = controller; self.ticket = ticket; self.model = model
    }

    private var rich: Bool { ticket.providerType == .zentao }

    /// The box: a few lines when empty, then as tall as what is written, up to where it scrolls instead.
    private static let boxHeight: ClosedRange<CGFloat> = 96...360
    /// A picture in the box: tall enough to tell which one it is.
    private static let pictureHeight: CGFloat = 160

    private func post() {
        let body = rich ? html.html : text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Files alone make a comment too.
        guard !body.isEmpty || !files.isEmpty, !posting else { return }
        posting = true
        Task {
            let ok = await model.postComment(ticket, body: body, files: files)
            posting = false
            if ok {
                files = []
                if rich { html = HtmlEditingController(); editorId = UUID(); uid = String(Int(Date().timeIntervalSince1970 * 1_000_000), radix: 16) } else { text = "" }
            } else {
                toasts?.show(appString("commentPostFailed", "Couldn't post comment"), kind: .error)
            }
        }
    }

    /// Uploads a comment image under this composer's id when the host gave a uid-aware hook, else its plain hook.
    private var uploader: EditorImageUploader? {
        let ticket = ticket, uid = uid
        if let up = controller.extensions.uploadImageWithUid { return { data, name in await up(ticket, uid, data, name) } }
        return controller.extensions.uploadImage.map { up in { data, name in await up(ticket, data, name) } }
    }

    public var body: some View {
        let c = theme.colors
        let hint = appString("writeCommentHint", "Write a comment…")
        VStack(alignment: .trailing, spacing: theme.spacing.s8) {
            if rich {
                RichTextEditor(controller: html, imageLoader: { [controller, ticket] url in await controller.fetchImage(ticket, url) },
                               onUploadImage: uploader,
                               onDropFiles: { dropped in files += dropped.map { DraftFile(name: $0.name, bytes: $0.bytes) } },
                               minHeight: Self.boxHeight.lowerBound, maxHeight: Self.boxHeight.upperBound,
                               imageMaxHeight: Self.pictureHeight, placeholder: hint)
                    .id(editorId)
                if !files.isEmpty { CommentFiles(files: $files) }
            } else {
                TextField(hint, text: $text, axis: .vertical).lineLimit(2...8).textFieldStyle(.plain)
                    .font(theme.typography.body).padding(theme.spacing.s8)
                    .background(c.panel2, in: RoundedRectangle(cornerRadius: theme.radii.md))
                    .overlay(RoundedRectangle(cornerRadius: theme.radii.md).stroke(c.line, lineWidth: theme.borders.hairline))
            }
            HStack(spacing: theme.spacing.s6) {
                if posting { ProgressView().controlSize(.small) }
                AppButton(appString("commentAction", "Comment"), kind: .primary, action: post).disabled(posting)
            }
        }
    }
}

/// The files that go with the comment, each to be taken off again.
private struct CommentFiles: View {
    @Environment(\.appTheme) private var theme
    @Binding var files: [DraftFile]

    var body: some View {
        FlowLayout(spacing: theme.spacing.s6) {
            ForEach(Array(files.enumerated()), id: \.offset) { index, file in
                EditorChip(label: file.name, systemImage: "paperclip") { files.remove(at: index) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
