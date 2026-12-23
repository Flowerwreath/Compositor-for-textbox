import AppKit
import Testing
@testable import Compositor

@MainActor struct StartScreenTests {
    /// The buttons are looked up in the presets by name: a renamed preset would drop out unnoticed.
    @Test func everyFeaturedSizeIsAPreset() {
        #expect(CanvasPreset.featured.map(\.title) == ["1080p", "4K", "Instagram Square", "Instagram Story"])
    }

    @Test func aRecentProjectShowsTheSmallPictureSavedInIt() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "StartScreen-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let project = folder.appending(path: "Poster.comp")
        try FileManager.default.createDirectory(at: project.appending(path: "QuickLook"), withIntermediateDirectories: true)
        #expect(await RecentProjectPreview.load(project) == nil, "saved without a preview")
        let image = try #require(try BrushRaster.context(width: 800, height: 400, mask: false).makeImage())
        let jpeg = try #require(NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [:]))
        try jpeg.write(to: project.appending(path: "QuickLook/Preview.jpg"))
        let preview = try #require(await RecentProjectPreview.load(project, side: 200))
        #expect(preview.width == 200 && preview.height == 100)
    }
}
