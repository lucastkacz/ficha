import FichaCore
import FichaData
import Foundation
import Testing

/// Tests on a card's side as the Mac's card form and editor edit it (#621):
/// the text made from a side's formatting reads back as that formatting, so
/// an edit keeps what it didn't touch; the list buttons, Option-Return and
/// Shift-Return make lines a list's items, and text again, and number them;
/// the numbers and markers are repaired as the user types; a line break is
/// always "\n"; and a list's markers never reach the side's text.
struct EditedTextTests {
    let bold = Formatting.Marks(isBold: true)
    let red = Formatting.Color(red: 0xC6, green: 0x28, blue: 0x28)

    @Test(
        "the text made from a formatting reads back as it, for marks, both lists, two lists in a row and a list between paragraphs",
        .bug(id: 621))
    func theTextMadeFromAFormattingReadsBackAsIt() {
        let formattings = [
            Formatting(blocks: [
                .paragraph([
                    Formatting.Run("Hola", marks: bold), Formatting.Run(" mundo, "),
                    Formatting.Run("en serif", marks: Formatting.Marks(isItalic: true, font: .serif, size: .title)),
                    Formatting.Run(" y en rojo", marks: Formatting.Marks(color: red)),
                ])
            ]),
            Formatting(blocks: [
                .list(.bulleted, items: [[Formatting.Run("uno")], [Formatting.Run("dos", marks: bold)]])
            ]),
            Formatting(blocks: [
                .list(.numbered, items: [[Formatting.Run("uno")], [Formatting.Run("dos")], [Formatting.Run("tres")]])
            ]),
            Formatting(blocks: [
                .list(.bulleted, items: [[Formatting.Run("a")]]), .list(.bulleted, items: [[Formatting.Run("b")]]),
                .list(.numbered, items: [[Formatting.Run("c")]]),
            ]),
            Formatting(blocks: [
                .paragraph([Formatting.Run("antes", marks: bold)]),
                .list(.numbered, items: [[Formatting.Run("uno")], [Formatting.Run("dos")]]),
                .paragraph([Formatting.Run("después")]),
            ]),
        ]

        for formatting in formattings {
            let reading = readBack(formatting)
            #expect(reading.formatting == formatting)
            #expect(reading.text == formatting.plainText)
        }
    }

    // The markers the editor writes are told from the user's characters by
    // their attribute, never by how a line starts.
    @Test(
        "an item's line break before a line that starts with a bullet or a number, and an item that ends in a line break, read back as they were",
        .bug(id: 621))
    func lineBreaksInAnItemReadBackAsTheyWere() {
        let formattings = [
            Formatting(blocks: [
                .list(.bulleted, items: [[Formatting.Run("uno\n• dos")], [Formatting.Run("tres")]])
            ]),
            Formatting(blocks: [
                .list(.numbered, items: [[Formatting.Run("uno\n2. dos")], [Formatting.Run("tres")]])
            ]),
            Formatting(blocks: [
                .list(.bulleted, items: [[Formatting.Run("uno\n")], [Formatting.Run("dos")]])
            ]),
        ]

        for formatting in formattings {
            #expect(readBack(formatting).formatting == formatting)
        }
    }

    // As a card's plain text can start a line.
    @Test("a line the user typed starting with a bullet or a number reads as text", .bug(id: 621))
    func aTypedBulletIsText() {
        let reading = EditedText.read(AttributedString("• uno\n1. dos"))

        #expect(reading.formatting == nil)
        #expect(reading.text == "• uno\n1. dos")
    }

    @Test(
        "what the user types before an item's marker or inside it goes in the item, and the marker's characters never reach the side's text",
        .bug(id: 621))
    func typingAtAMarkerLeavesItOutOfTheText() {
        let list = Formatting(blocks: [.list(.numbered, items: [[Formatting.Run("uno")], [Formatting.Run("dos")]])])
        var text = EditedText.attributedString(of: list, text: list.plainText)

        // "1. uno\n2. dos": "y" after the second item's number, then "x"
        // before the first item's marker.
        text.insert(AttributedString("y"), at: index(8, in: text))
        text.insert(AttributedString("x"), at: text.startIndex)
        let reading = EditedText.read(text)

        let typed = Formatting(blocks: [
            .list(.numbered, items: [[Formatting.Run("xuno")], [Formatting.Run("ydos")]])
        ])
        #expect(reading.formatting == typed)
        #expect(reading.text == typed.plainText)
    }

    @Test(
        "making lines a numbered list writes each item's marker and number, and making them text again takes the markers out",
        .bug(id: 621))
    func makingLinesAListAndTextAgain() {
        var edited = EditedText(text: AttributedString("uno\ndos"), selection: 0..<7)

        edited.switchList(.numbered)
        let inList = (text: String(edited.text.characters), reading: edited.reading, style: edited.listStyle)
        edited.switchList(.numbered)

        #expect(inList.text == "1. uno\n2. dos")
        #expect(
            inList.reading.formatting
                == Formatting(blocks: [.list(.numbered, items: [[Formatting.Run("uno")], [Formatting.Run("dos")]])]))
        #expect(inList.style == .numbered)
        #expect(String(edited.text.characters) == "uno\ndos")
        #expect(edited.reading.formatting == nil)
        #expect(edited.reading.text == "uno\ndos")
        #expect(edited.listStyle == nil)
    }

    // The commonest case: an empty New Card, Bulleted List, and typing.
    @Test(
        "making an empty side a list puts the insertion point past its marker, so what the user types goes in the item",
        .bug(id: 621))
    func anEmptySideMadeAListTakesWhatIsTyped() {
        var edited = EditedText(text: AttributedString(), selection: 0..<0)

        edited.switchList(.bulleted)
        let selection = edited.selection
        edited.text.insert(AttributedString("uno"), at: index(selection.lowerBound, in: edited.text))

        #expect(selection == 2..<2)
        #expect(edited.reading.formatting == Formatting(blocks: [.list(.bulleted, items: [[Formatting.Run("uno")]])]))
    }

    @Test(
        "a new item starts after the item the insertion point is in, the insertion point past its marker, and not outside a list",
        .bug(id: 621))
    func startingANewItem() {
        let list = Formatting(blocks: [.list(.bulleted, items: [[Formatting.Run("uno")]])])
        var edited = EditedText(text: EditedText.attributedString(of: list, text: list.plainText), selection: 5..<5)
        var plain = EditedText(text: AttributedString("uno"), selection: 3..<3)

        let started = edited.startItem()
        let selection = edited.selection
        edited.text.insert(AttributedString("dos"), at: index(selection.lowerBound, in: edited.text))
        let startedInText = plain.startItem()

        #expect(started)
        #expect(selection == 8..<8)
        #expect(
            edited.reading.formatting
                == Formatting(blocks: [.list(.bulleted, items: [[Formatting.Run("uno")], [Formatting.Run("dos")]])]))
        #expect(!startedInText)
        #expect(String(plain.text.characters) == "uno")
    }

    @Test("a numbered list numbers its items again when one starts in it, and when one leaves it", .bug(id: 621))
    func aNumberedListNumbersItsItemsAgain() {
        let list = Formatting(blocks: [
            .list(.numbered, items: [[Formatting.Run("uno")], [Formatting.Run("dos")], [Formatting.Run("tres")]])
        ])
        var started = EditedText(text: EditedText.attributedString(of: list, text: list.plainText), selection: 6..<6)
        var left = EditedText(text: EditedText.attributedString(of: list, text: list.plainText), selection: 7..<13)

        _ = started.startItem()
        left.switchList(.numbered)

        #expect(String(started.text.characters) == "1. uno\n2. \n3. dos\n4. tres")
        #expect(started.selection == 10..<10)
        #expect(String(left.text.characters) == "1. uno\ndos\n1. tres")
        #expect(
            left.reading.formatting
                == Formatting(blocks: [
                    .list(.numbered, items: [[Formatting.Run("uno")]]), .paragraph([Formatting.Run("dos")]),
                    .list(.numbered, items: [[Formatting.Run("tres")]]),
                ]))
    }

    @Test(
        "a line break pasted as CR LF, CR, U+2028 or U+2029 reads as a new line, in plain text and in formatted text",
        .bug(id: 621))
    func pastedLineBreaksReadAsNewLines() {
        var formatted = AttributedString("uno", attributes: attributes(bold))
        formatted.append(AttributedString("\r\ndos"))

        let plain = EditedText.read(AttributedString("uno\u{2028}dos\u{2029}tres\r\ncuatro\rcinco"))
        let reading = EditedText.read(formatted)

        #expect(plain.formatting == nil)
        #expect(plain.text == "uno\ndos\ntres\ncuatro\ncinco")
        #expect(
            reading.formatting
                == Formatting(blocks: [.paragraph([Formatting.Run("uno", marks: bold), Formatting.Run("\ndos")])]))
        #expect(reading.text == "uno\ndos")
    }

    // NSTextView would type U+2028 for Shift-Return and Control-Return.
    @Test(
        "a line break goes in the selection's place as a new line, in the item in a list, the insertion point after it",
        .bug(id: 621))
    func aLineBreakIsANewLine() {
        let list = Formatting(blocks: [.list(.bulleted, items: [[Formatting.Run("uno")]])])
        var inList = EditedText(text: EditedText.attributedString(of: list, text: list.plainText), selection: 4..<4)
        var plain = EditedText(text: AttributedString("unodos"), selection: 3..<3)

        inList.insertLineBreak()
        plain.insertLineBreak()

        #expect(String(inList.text.characters) == "• un\no")
        #expect(inList.selection == 5..<5)
        #expect(
            inList.reading.formatting == Formatting(blocks: [.list(.bulleted, items: [[Formatting.Run("un\no")]])]))
        #expect(String(plain.text.characters) == "uno\ndos")
        #expect(plain.selection == 4..<4)
        #expect(plain.reading.formatting == nil)
        #expect(plain.reading.text == "uno\ndos")
    }

    @Test("deleting a numbered list's item numbers the items after it again", .bug(id: 621))
    func deletingAnItemNumbersTheListAgain() {
        let list = Formatting(blocks: [
            .list(.numbered, items: [[Formatting.Run("uno")], [Formatting.Run("dos")], [Formatting.Run("tres")]])
        ])
        var edited = EditedText(text: EditedText.attributedString(of: list, text: list.plainText), selection: 7..<7)

        // "1. uno\n2. dos\n3. tres": "2. dos" and the line break after it.
        edited.text.removeSubrange(range(7, 14, in: edited.text))
        let neededNumbering = edited.needsNumbering
        edited.numberItems()

        #expect(neededNumbering)
        #expect(String(edited.text.characters) == "1. uno\n2. tres")
        #expect(!edited.needsNumbering)
        #expect(
            edited.reading.formatting
                == Formatting(blocks: [.list(.numbered, items: [[Formatting.Run("uno")], [Formatting.Run("tres")]])]))
    }

    @Test(
        "what the user types before an item's marker goes in the item, after the marker, whole at the line's start",
        .bug(id: 621))
    func typingBeforeAMarkerPutsItBackAtTheLinesStart() {
        let list = Formatting(blocks: [.list(.bulleted, items: [[Formatting.Run("uno")], [Formatting.Run("dos")]])])
        var edited = EditedText(text: EditedText.attributedString(of: list, text: list.plainText), selection: 7..<7)

        // "• uno\n• dos": "x" at the second line's start, before its marker.
        edited.text.insert(AttributedString("x"), at: index(6, in: edited.text))
        edited.numberItems()

        #expect(String(edited.text.characters) == "• uno\n• xdos")
        #expect(edited.selection == 9..<9)
        #expect(
            edited.reading.formatting
                == Formatting(blocks: [.list(.bulleted, items: [[Formatting.Run("uno")], [Formatting.Run("xdos")]])]))
    }

    @Test(
        "deleting part of an item's marker makes its line text again, as Delete at an item's start does in Notes",
        .bug(id: 621))
    func deletingPartOfAMarkerMakesTheLineText() {
        let list = Formatting(blocks: [.list(.bulleted, items: [[Formatting.Run("uno")], [Formatting.Run("dos")]])])
        var edited = EditedText(text: EditedText.attributedString(of: list, text: list.plainText), selection: 7..<7)

        // "• uno\n• dos": the space after the second item's bullet, as
        // Delete after it takes it.
        edited.text.removeSubrange(range(7, 8, in: edited.text))
        edited.numberItems()

        #expect(String(edited.text.characters) == "• uno\ndos")
        #expect(edited.selection == 6..<6)
        #expect(
            edited.reading.formatting
                == Formatting(blocks: [
                    .list(.bulleted, items: [[Formatting.Run("uno")]]), .paragraph([Formatting.Run("dos")]),
                ]))
    }

    /// `formatting`'s text as the editor edits it, read back.
    private func readBack(_ formatting: Formatting) -> EditedText.Reading {
        EditedText.read(EditedText.attributedString(of: formatting, text: formatting.plainText))
    }

    /// The attributes of a run with `marks`, as the editor's text has them.
    private func attributes(_ marks: Formatting.Marks) -> AttributeContainer {
        var container = AttributeContainer()
        EditedText.setMarks(marks, in: &container)
        return container
    }

    /// The range of `text` from `start` up to `end`, in Unicode scalars from
    /// its start.
    private func range(_ start: Int, _ end: Int, in text: AttributedString) -> Range<AttributedString.Index> {
        index(start, in: text)..<index(end, in: text)
    }

    /// The place `offset` Unicode scalars from `text`'s start.
    private func index(_ offset: Int, in text: AttributedString) -> AttributedString.Index {
        text.unicodeScalars.index(text.unicodeScalars.startIndex, offsetBy: offset)
    }
}
