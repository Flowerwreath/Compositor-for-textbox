import SwiftUI

/// What can be done with a selection, for the canvas's right-click menu and the selection tools' bar: each has the
/// same name, and is available at the same times, in both and in the menu bar.
enum SelectionCommand: CaseIterable {
    case deselect, inverse, feather, expand, contract, layerViaCopy, layerViaCut, transform, contentAwareFill

    /// The right-click menu, in Photoshop's order, with a line between groups.
    static let menuGroups: [[SelectionCommand]] = [
        [.deselect, .inverse], [.feather, .expand, .contract], [.layerViaCopy, .layerViaCut], [.transform, .contentAwareFill],
    ]

    var title: LocalizedStringResource {
        switch self {
        case .deselect: "Deselect"
        case .inverse: "Inverse"
        case .feather: "Feather…"
        case .expand: "Expand…"
        case .contract: "Contract…"
        case .layerViaCopy: "Layer via Copy"
        case .layerViaCut: "Layer via Cut"
        case .transform: "Transform Selection"
        case .contentAwareFill: "Content-Aware Fill…"
        }
    }

    func isAvailable(in session: EditorSession) -> Bool {
        guard session.selection != nil else { return false }
        return switch self {
        case .deselect, .inverse: session.canEditSelection
        case .feather, .expand, .contract: session.canModifySelection
        case .layerViaCopy: session.canCopyPixels
        case .layerViaCut: session.canLayerViaCut
        case .transform: session.canTransformSelection
        case .contentAwareFill: session.canContentAwareFill
        }
    }

    func run(in session: EditorSession) {
        guard isAvailable(in: session) else { return }
        switch self {
        case .deselect: session.deselect()
        case .inverse: session.invertSelection()
        case .feather: session.promptSelectionAmount(.feather)
        case .expand: session.promptSelectionAmount(.expand)
        case .contract: session.promptSelectionAmount(.contract)
        case .layerViaCopy: session.layerViaCopy()
        case .layerViaCut: Task { await session.layerViaCut() }
        case .transform: session.transformCommand()
        case .contentAwareFill: session.beginFilter(.contentAwareFill)
        }
    }
}

/// The selection tools' bar while something is selected: a new layer from the selection, and Deselect. They sit past
/// the options that scroll, so a narrow window doesn't hide them.
struct SelectionActions: View {
    let session: EditorSession

    var body: some View {
        if let selection = session.selection {
            HStack(spacing: ToolHeaderStyle.spacing) {
                if selection.isEmpty { Text("Empty selection").foregroundStyle(.secondary) }
                else {
                    button(.layerViaCopy).help("Copy the selected pixels to a new layer")
                    button(.layerViaCut).help("Cut the selected pixels out of their layer, onto a new one")
                }
                button(.deselect)
            }
            .fixedSize()
        }
    }

    private func button(_ command: SelectionCommand) -> some View {
        Button { command.run(in: session) } label: { Text(command.title) }
            .disabled(!command.isAvailable(in: session))
    }
}
