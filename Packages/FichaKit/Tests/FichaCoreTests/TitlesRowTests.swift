import FichaCore
import Testing

/// Tests on the guess that a text's first row is a row of titles, which Import
/// Cards… turns First row is titles on for (#674, ADR 0058): its two fields are
/// title words, from a short list in English and Spanish.
struct TitlesRowTests {
    @Test(
        "a row of two title words in English or Spanish, in any case, with or without accents or spaces around, is guessed as titles",
        .bug(id: 674),
        arguments: [
            ("Front", "Back"), ("front", "back"), ("Question", "Answer"), ("Term", "Definition"), ("Word", "Meaning"),
            ("Frente", "Dorso"), ("PREGUNTA", "RESPUESTA"), ("Palabra", "Significado"), ("Término", "Definición"),
            ("termino", "definicion"), ("Back", "Front"), (" Front ", "Back "),
        ])
    func titleWordsAreGuessedAsTitles(front: String, back: String) {
        #expect(CardsTextFile.isTitlesRow(front: front, back: back))
    }

    @Test(
        "a row with a card's front or back, a blank field, or one title word twice, isn't guessed as titles",
        .bug(id: 674),
        arguments: [
            ("serendipia", "Un hallazgo por casualidad."), ("Front", "Un lado"), ("Pregunta", "¿Qué es?"),
            ("Back", "Back"), ("Frente", ""), ("Front side", "Back side"),
        ])
    func otherRowsArent(front: String, back: String) {
        #expect(!CardsTextFile.isTitlesRow(front: front, back: back))
    }
}
