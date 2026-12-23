import AppKit
import SwiftUI
import Testing
@testable import Compositor

/// The canvas's right-click menu for a selection, and the buttons the selection tools' bar shows with one.
@MainActor
struct SelectionMenuTests {
    /// A 100×100 canvas with a red layer over the whole of it, in a canvas view.
    private func makeCanvas() async -> (EditorSession, CanvasView, NSWindow) {
        let session = EditorSession()
        session.createDocument(width: 100, height: 100, emptyLayer: true)
        session.setPaletteColor(PaletteColor(red: 1, green: 0, blue: 0), background: false)
        await session.fillSelection(with: .foreground)
        session.selectTool(.marquee)
        let canvas = CanvasView(session: session)
        canvas.frame = CGRect(x: 0, y: 0, width: 400, height: 400)
        session.viewport.resize(to: canvas.bounds.size, backingScale: 1, documentSize: nil)
        let window = NSWindow(contentRect: canvas.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = canvas
        return (session, canvas, window)
    }
    private func select(_ session: EditorSession, _ rect: CGRect = CGRect(x: 10, y: 10, width: 20, height: 20)) {
        session.applySelection(CGPath(rect: rect, transform: nil), mode: .replace, name: "Select")
    }
    private func menu(_ canvas: CanvasView, at pixel: CGPoint = CGPoint(x: 15, y: 15)) throws -> NSMenu? {
        let session = canvas.session
        let point = session.viewport.viewPoint(from: pixel, documentSize: try #require(session.document).size)
        return canvas.menu(for: try #require(NSEvent.mouseEvent(with: .rightMouseDown, location: canvas.convert(point, to: nil),
            modifierFlags: [], timestamp: 0, windowNumber: canvas.window?.windowNumber ?? 0, context: nil, eventNumber: 0,
            clickCount: 1, pressure: 1)))
    }
    private func choose(_ title: String, in menu: NSMenu) throws {
        let item = try #require(menu.items.first { $0.title == title })
        #expect(item.isEnabled)
        #expect(NSApplication.shared.sendAction(try #require(item.action), to: item.target, from: item))
    }

    @Test func rightClickingWithASelectionOffersItsCommands() async throws {
        let (session, canvas, window) = await makeCanvas()
        defer { window.contentView = nil }
        #expect(try menu(canvas) == nil, "nothing selected")
        select(session)
        let shown = try #require(try menu(canvas))
        #expect(shown.items.map { $0.isSeparatorItem ? "-" : $0.title } == [
            "Deselect", "Inverse", "-", "Feather…", "Expand…", "Contract…", "-", "Layer via Copy", "Layer via Cut", "-",
            "Transform Selection", "Content-Aware Fill…"])
        #expect(try menu(canvas, at: CGPoint(x: 80, y: 80))?.items.count == shown.items.count, "anywhere on the canvas")
        try choose("Deselect", in: shown)
        #expect(session.selection == nil)
    }

    @Test func layerViaCutFromTheMenuMakesTheLayer() async throws {
        let (session, canvas, window) = await makeCanvas()
        defer { window.contentView = nil }
        select(session)
        try choose("Layer via Cut", in: try #require(try menu(canvas)))
        for _ in 0..<200 where session.document?.layers.count != 2 { try await Task.sleep(for: .milliseconds(10)) }
        #expect(session.document?.layers.count == 2 && session.history.undoName == "Layer via Cut")
        #expect(session.activeLayer?.size == CGSize(width: 20, height: 20))
    }

    /// A hidden layer's pixels can't be cut, but the selection itself can still be changed.
    @Test func commandsThatCantRunAreGreyed() async throws {
        let (session, canvas, window) = await makeCanvas()
        defer { window.contentView = nil }
        select(session)
        session.document?.layers[0].isVisible = false
        let shown = try #require(try menu(canvas))
        func enabled(_ title: String) -> Bool? { shown.items.first { $0.title == title }?.isEnabled }
        #expect(!shown.autoenablesItems)
        #expect(enabled("Layer via Cut") == false && enabled("Transform Selection") == false)
        #expect(enabled("Deselect") == true && enabled("Inverse") == true)
    }

    /// Brushes resize with a right-drag, so they get no menu; text under the pointer keeps its flips, below the selection's.
    @Test func brushesKeepTheirRightDragAndTextItsFlips() async throws {
        let (session, canvas, window) = await makeCanvas()
        defer { window.contentView = nil }
        session.beginText(in: CGRect(x: 5, y: 5, width: 60, height: 40))
        session.textDraft?.style.content = "Hi"
        #expect(session.applyText(try #require(session.textDraft)))
        select(session)
        session.selectTool(.marquee)
        let titles = try #require(try menu(canvas)).items.map(\.title)
        #expect(titles.first == "Deselect" && titles.suffix(2) == ["Flip Horizontal", "Flip Vertical"])
        session.selectTool(.brush)
        #expect(try menu(canvas) == nil)
    }

    /// The bar takes on the buttons with a selection, and drops them without one.
    @Test func theSelectionBarShowsLayerButtonsWithASelection() async throws {
        let (session, _, window) = await makeCanvas()
        defer { window.contentView = nil }
        func width() -> CGFloat { NSHostingView(rootView: SelectionActions(session: session)).fittingSize.width }
        #expect(width() == 0)
        select(session)
        #expect(width() > 200)
    }
}
