import Foundation

extension CardsTextFile {
    /// Whether a text's first row, whose first two fields are `front` and
    /// `back`, is a row of titles, which Import Cards… leaves out at first
    /// (#674, ADR 0058): both are title words, two different ones, from a
    /// short list in English and Spanish, with case, accents and spaces
    /// around ignored, such as Front and Back, or Pregunta and Respuesta.
    /// Without the guess, a spreadsheet's row of titles would come in as a
    /// card.
    public static func isTitlesRow(front: String, back: String) -> Bool {
        let front = titleKey(front)
        let back = titleKey(back)
        return front != back && titleWords.contains(front) && titleWords.contains(back)
    }

    /// `field` as the list of title words holds it: without spaces around,
    /// in lowercase and without accents.
    private static func titleKey(_ field: String) -> String {
        field.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    /// The words a row of titles holds, as `titleKey(_:)` writes them: a
    /// side's names in English and in Spanish (ADR 0058's provisional list).
    private static let titleWords: Set<String> = [
        "front", "back", "question", "answer", "term", "definition", "word", "meaning",
        "frente", "dorso", "pregunta", "respuesta", "termino", "definicion", "palabra", "significado",
    ]
}
