/// Ported from: lib/features/chat/presentation/widgets/chat_staged_files.dart
import AppKit
import CoreUI
import ImageIO
import SwiftUI

/// The files dropped, pasted or picked that wait above the input: their thumbnails, each removable. The input below stays
/// open, so a message can be typed to go with them; Enter sends both, Esc removes the files.
struct StagedFilesStrip: View {
    @Environment(\.appTheme) private var theme
    let files: [StagedFile]
    let onClear: () -> Void
    let onRemove: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.s6) {
            FlowThumbs(files: files, onRemove: onRemove)
            HStack(spacing: theme.spacing.s8) {
                Text(appString("chatStagedFilesHint", "Enter sends · Esc removes all"))
                    .font(theme.typography.caption).foregroundStyle(theme.colors.tx3)
                Spacer(minLength: 0)
                AppSmallButton(action: onClear) { Text(appString("chatRemoveAttachment", "Remove")).font(theme.typography.caption) }
                    .foregroundStyle(theme.colors.tx2).pointerStyle(.link)
            }
        }
        .padding(EdgeInsets(top: theme.spacing.s10, leading: theme.spacing.s16, bottom: 0, trailing: theme.spacing.s16))
    }
}

/// One button keeps focus while its label changes between a quick like and sending the draft.
struct ComposerSendButton: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let sendLike: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if sendLike {
                    Text(verbatim: "👍").font(.system(size: 26))
                } else {
                    Image(systemName: "paperplane.fill").font(.system(size: theme.sizes.icon16))
                        .foregroundStyle(theme.colors.accentTx)
                        .frame(width: theme.sizes.control36, height: theme.sizes.control36)
                        .background(theme.colors.accent, in: Circle())
                }
            }
            .frame(width: theme.sizes.control36, height: theme.sizes.control36).contentShape(Circle())
            .animation(reduceMotion ? nil : .easeOut(duration: theme.motion.fast), value: sendLike)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(sendLike ? appString("chatSendLike", "Send a like") : appString("chatSend", "Send"))
        .help(sendLike ? appString("chatSendLike", "Send a like") : "\(appString("chatSend", "Send")) · \(appString("chatSendHint", "Enter to send · Shift+Enter for a new line"))")
    }
}

private struct FlowThumbs: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let files: [StagedFile]
    let onRemove: (UUID) -> Void
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: theme.spacing.s10) {
                ForEach(files) { file in
                    StagedThumb(file: file) { onRemove(file.id) }
                        .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.94)))
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: theme.motion.fast), value: files.map(\.id))
        }
    }
}

/// One waiting file: an image's thumbnail, else its type glyph and name, with a remove button in the corner.
private struct StagedThumb: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let file: StagedFile
    let onRemove: () -> Void
    @State private var image: NSImage?
    private var side: CGFloat { theme.sizes.control36 * 2 }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: theme.radii.md).fill(theme.colors.panel2)
            if let image {
                Image(nsImage: image).resizable().scaledToFill().frame(width: side, height: side).clipShape(RoundedRectangle(cornerRadius: theme.radii.md))
            } else {
                VStack(spacing: theme.spacing.s4) {
                    Image(systemName: isVideoName(file.name) ? "film" : "doc").font(.system(size: theme.sizes.icon20)).foregroundStyle(theme.colors.tx2)
                    Text(file.name).font(theme.typography.caption).foregroundStyle(theme.colors.tx2).lineLimit(1).padding(.horizontal, theme.spacing.s4)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            AppSmallButton(outset: theme.spacing.s4, action: onRemove) {
                Image(systemName: "xmark").font(.system(size: theme.sizes.icon12, weight: .bold)).foregroundStyle(theme.colors.onScrim)
                    .frame(width: theme.sizes.icon20, height: theme.sizes.icon20)
                    .background(theme.colors.scrim.opacity(0.5), in: Circle())
            }
            .padding(theme.spacing.s4).help(appString("chatRemoveAttachment", "Remove"))
        }
        .frame(width: side, height: side)
        .help(file.name)
        .task(id: file.id) {
            guard ChatStaging.isImageName(file.name) else { return }
            let data = file.data, px = side * 2
            let thumbnail = await Task.detached { StagedThumb.thumbnail(data, maxPixel: px) }.value
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: theme.motion.fast)) { image = thumbnail }
        }
    }

    nonisolated static func thumbnail(_ data: Data, maxPixel: CGFloat) -> NSImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceThumbnailMaxPixelSize: maxPixel]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary).map { NSImage(cgImage: $0, size: .zero) }
    }
}
