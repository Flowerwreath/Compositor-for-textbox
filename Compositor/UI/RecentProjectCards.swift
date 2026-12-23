import ImageIO
import SwiftUI

/// The last few projects, on the start screen: a picture of each with its name, opened with a click. File > Open Recent
/// has the whole list.
struct RecentProjectCards: View {
    static let limit = 4
    let urls: [URL]
    let open: (URL) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recent projects").font(CompositorText.control.weight(.medium))
            HStack(alignment: .top, spacing: 12) {
                ForEach(urls.prefix(Self.limit), id: \.self) { url in
                    RecentProjectCard(url: url) { open(url) }
                }
                // Fewer than a full row keep a card's width instead of stretching across it.
                ForEach(0..<max(0, Self.limit - urls.count), id: \.self) { _ in
                    Color.clear.frame(maxWidth: .infinity).frame(height: 1)
                }
            }
        }
    }
}

private struct RecentProjectCard: View {
    let url: URL
    let open: () -> Void
    @State private var preview: CGImage?
    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let name = url.deletingPathExtension().lastPathComponent
        Button(action: open) {
            VStack(alignment: .leading, spacing: 6) {
                shape.fill(.quaternary.opacity(hovering ? 0.9 : 0.5))
                    .overlay {
                        if let preview {
                            Image(decorative: preview, scale: 1).resizable().scaledToFit().padding(4)
                        } else {
                            Image(systemName: "photo").font(.system(size: 17)).foregroundStyle(.tertiary)
                        }
                    }
                    .overlay { shape.strokeBorder(CompositorAppearance.ink.opacity(hovering ? 0.3 : 0.1)) }
                    .clipShape(shape)
                    .frame(height: 68)
                Text(name).font(CompositorText.detail).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(Text(verbatim: url.path(percentEncoded: false)))
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityIdentifier("recentProject")
        .task(id: url) { preview = await RecentProjectPreview.load(url) }
    }
}

nonisolated enum RecentProjectPreview {
    /// The picture saved in the project for Quick Look, made small; nil for one saved without it, or one that can't be
    /// read.
    @concurrent static func load(_ project: URL, side: Int = 240) async -> CGImage? {
        let scoped = project.startAccessingSecurityScopedResource()
        defer { if scoped { project.stopAccessingSecurityScopedResource() } }
        let file = project.appending(path: "QuickLook/Preview.jpg")
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ] as CFDictionary)
    }
}
