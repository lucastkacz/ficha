import ArgumentParser
import FichaData

/// `ficha fix`: fixes a flagged card with new content. It reads the card as
/// JSON from standard input, like `ficha add`.
struct FixCommand: EngineCommand {
    static let configuration = CommandConfiguration(
        commandName: "fix",
        abstract: "Fix a flagged card with new content, read as JSON from standard input.",
        discussion: """
            The card is a JSON object with \(cardFields). It replaces the card's content. \(fileFields) \
            \(filesKept) For example:

              ficha fix 7 <<'EOF'
              {"type": "word", "front": "serendipia",
               "back": "Un hallazgo valioso que se da por casualidad. Por ejemplo: «Fue pura serendipia: entré a la librería por la lluvia y salí con mi libro favorito».",
               "tags": ["etimología"], "source": "Un ensayo de Borges"}
              EOF

            \(htmlField) With html true, a side's formatting is the HTML's, or none when it has no formatting; \
            without it, a side whose text stays the same keeps its formatting, and one whose text changed loses \
            it, as `ficha cards` prints it in "frontHTML" and "backHTML".

            bothWays true or false switches Both ways on or off, so the card comes back first too, its back on \
            top, or doesn't; left out, the card keeps its own. deck moves the card's home, the deck it lives in, \
            to that deck; left out, it stays in its own. alsoIn is ignored: the card stays in its other decks, \
            which `ficha add-to-deck` and `ficha remove-from-deck` change.

            Only a flagged card can be fixed. Its flag goes, and it goes back to your reviews, with its progress, \
            unless every deck it's in is set aside, and the command prints it.
            """
    )

    @Argument(help: "The flagged card's id, as `ficha cards` shows it, with its note in \"flag\".")
    var cardID: Int64

    func validate() throws {
        try CardsInput.fixedCard.requireStandardInput()
    }

    func run(on engine: Engine) async throws -> any Encodable {
        try await engine.fix(cardID, with: card(in: standardInput(), as: .fixedCard))
    }
}
