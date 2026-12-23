import AppKit
import SwiftUI
import Testing
@testable import Compositor

@MainActor struct ToolHeaderTests {
    @Test func aBarThatFitsHidesNothing() {
        let bar = ToolHeaderOverflow(offset: 0, contentWidth: 700, visibleWidth: 800)
        #expect(!bar.hidesLeading && !bar.hidesTrailing)
        #expect(!ToolHeaderOverflow(offset: 0, contentWidth: 801, visibleWidth: 800).hidesTrailing, "rounding")
    }

    /// The arrows step through a long bar and stop at its ends, where each one goes away.
    @Test func arrowsReachBothEndsOfALongBar() {
        var bar = ToolHeaderOverflow(offset: 0, contentWidth: 1300, visibleWidth: 600)
        #expect(!bar.hidesLeading && bar.hidesTrailing)
        bar.offset = bar.target(forward: true)
        #expect(bar.offset == 450)
        #expect(bar.hidesLeading && bar.hidesTrailing)
        bar.offset = bar.target(forward: true)
        #expect(bar.offset == 700, "the end, not past it")
        #expect(bar.hidesLeading && !bar.hidesTrailing)
        bar.offset = bar.target(forward: false)
        bar.offset = bar.target(forward: false)
        #expect(bar.offset == 0)
    }

    private func session() throws -> EditorSession {
        let session = EditorSession()
        session.createDocument(width: 100, height: 100)
        let image = try #require(try BrushRaster.context(width: 40, height: 40, mask: false).makeImage())
        session.insert(ImportedImage(image: image, thumbnail: image, name: "One"))
        session.selectTool(.move)
        return session
    }

    /// Cancel and Apply take room in the Move bar only while there's something to cancel or apply.
    @Test func theMoveBarKeepsNoRoomForUnseenButtons() throws {
        let session = try session()
        func width() -> CGFloat {
            NSHostingView(rootView: TransformInspector(session: session).fixedSize()).fittingSize.width
        }
        let idle = width()
        session.beginTransform(persistent: true)
        #expect(width() > idle + 60)
    }

    /// Unseen, they still take Escape and Return: a handle drag in progress has no other way to be canceled.
    @Test func escapeCancelsADragWhileTheButtonsAreUnseen() async throws {
        let session = try session()
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 1400, height: 50), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: TransformInspector(session: session))
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        session.beginTransform(persistent: false)
        #expect(session.transformEdit != nil)
        try await Task.sleep(for: .milliseconds(100))
        let escape = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}",
            isARepeat: false, keyCode: 53))
        #expect(window.performKeyEquivalent(with: escape))
        #expect(session.transformEdit == nil)
    }
}
