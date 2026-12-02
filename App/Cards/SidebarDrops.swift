import AppKit
import FichaData
import SwiftUI
import UniformTypeIdentifiers

// Dragging in the Cards window onto its sidebar's decks and folders (ADR
// 0024, ADR 0052): cards from the grid, which move to the deck they're
// dropped on, as Change Deck moves them, or, dropped with ⌥ held, are put in
// it too, as Add to Deck… puts them (#622), and a deck's row, which goes into
// the folder it's dropped on, or the folder of the deck it's dropped on, or
// out of any on the Your Decks section's title. `CardsWindowState`
// decides which drops it takes (`CardsWindowDeckEdits.swift`); this file
// carries what's dragged, hands what's dropped to it as it came, and draws
// where it lands.

/// What Lucas drags onto the sidebar's decks, as the window's state names
/// it: a tile of the grid, with the other selected ones when it's one of
/// them, all in one drag, or a deck's row. It stays within Ficha, under a
/// type of its own, so no other app takes it.
nonisolated struct SidebarDrag: Codable, Sendable, Transferable {
    let dragged: [CardsWindowState.Dragged]

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .sidebarDrag)
            .visibility(.ownProcess)
    }
}

extension UTType {
    /// The type of what Lucas drags onto the sidebar's decks, the app's own,
    /// as its Info.plist exports it, under the app's bundle identifier, so
    /// Ficha and Ficha Dev each have theirs.
    nonisolated static let sidebarDrag = UTType(exportedAs: AppVariant.current.sidebarDragIdentifier)
}

/// Where Lucas drops cards or a deck in the sidebar, a deck's row, a
/// folder's or the Your Decks section's title, as wide as the list,
/// highlighted while he holds
/// them over it. `drop` takes what's dropped, and whether ⌥ is held as it's
/// dropped, and says whether it took it: when it doesn't, it goes back where
/// it came from.
private struct SidebarDropTarget: ViewModifier {
    let drop: ([CardsWindowState.Dragged], Bool) -> Bool
    @State private var isTargeted = false

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
            .background(
                isTargeted ? AnyShapeStyle(.tint.opacity(0.3)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 4)
            )
            .dropDestination(for: SidebarDrag.self) { items, _ in
                // The drop says nothing of the keys held, so the keyboard
                // says it, as the drop happens.
                drop(items.flatMap(\.dragged), NSEvent.modifierFlags.contains(.option))
            } isTargeted: {
                isTargeted = $0
            }
    }
}

extension View {
    /// The view as a place in the sidebar where Lucas drops cards or a deck,
    /// highlighted while he holds them over it, which `drop` takes, with
    /// whether ⌥ is held as they're dropped, saying whether it took them.
    func takingSidebarDrops(_ drop: @escaping ([CardsWindowState.Dragged], Bool) -> Bool) -> some View {
        modifier(SidebarDropTarget(drop: drop))
    }

    /// The view, which Lucas drags as `dragged`, a deck onto a folder's row,
    /// another deck's or the Your Decks section's title; or as it is, when
    /// `dragged` is nil, as for Default, which stays where it is. A tile of the grid drags its
    /// cards itself (`CardGrid`).
    @ViewBuilder
    func dragging(_ dragged: CardsWindowState.Dragged?) -> some View {
        if let dragged {
            draggable(SidebarDrag(dragged: [dragged]))
        } else {
            self
        }
    }
}
