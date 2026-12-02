import FichaCore
import Foundation

/// The formatting of each side of a card (ADR 0052), or none: a side with
/// none is plain text.
public struct SideFormatting: Sendable, Equatable {
    public internal(set) var front: Formatting?
    public internal(set) var back: Formatting?

    init(front: Formatting? = nil, back: Formatting? = nil) {
        self.front = front
        self.back = back
    }

    /// The formatting of `side`, or nil for none.
    public subscript(side: CardSide) -> Formatting? {
        get {
            switch side {
            case .front: front
            case .back: back
            }
        }
        set {
            switch side {
            case .front: front = newValue
            case .back: back = newValue
            }
        }
    }
}

extension CardsWindowState {
    /// Changes the formatting of `side` of the card the user edits to
    /// `formatting`, as the editor's bar and the user's typing change it,
    /// while they edit one. Save gives each side the formatting
    /// `editedFormatting` holds for it: a side the editor never changed
    /// keeps the card's, and nil leaves the side with none, though its text
    /// stays the same, which a content alone can't say, since a side given
    /// no HTML and the same text keeps the card's
    /// (`CardContent.keepingFormatting(front:frontHTML:back:backHTML:)`).
    /// Until #621's code round, Save leaves it out.
    public mutating func setFormattingInEditor(_ formatting: Formatting?, on side: CardSide) {
        guard case .card = editing else { return }
        editedFormatting[side] = formatting
    }
}
