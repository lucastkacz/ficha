import Foundation

extension CardsTextFile {
    /// Whether a text's first row, whose first two fields are `front` and
    /// `back`, is a row of titles, which Import Cards… leaves out at first
    /// (#674, ADR 0058).
    public static func isTitlesRow(front: String, back: String) -> Bool {
        false
    }
}
