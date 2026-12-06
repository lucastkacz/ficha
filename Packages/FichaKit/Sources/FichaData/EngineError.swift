import FichaCore
import Foundation

/// What can go wrong in the engine. Each message says what happened and what
/// to do about it, in English, and is looked up in the main bundle (ADR 0009),
/// whose String Catalog holds it, with each message added by hand, as
/// CODING_STANDARDS.md says. The `ficha` CLI's main bundle is its own folder
/// in the app, Contents/Helpers, which has no catalog, so the CLI prints each
/// message from its key, its English text.
public enum EngineError: Error, Equatable {
    /// The database has migrations this version doesn't know: a newer version
    /// of Ficha migrated it, so this one refuses to open it.
    case migratedByNewerVersion
    /// A new card, the one at this position, from 0, among the cards a list
    /// `ficha add` adds, has a side, its front or its back, with neither
    /// text, an image nor a sound.
    case blankSideOnNewCard(position: Int)
    /// A `ficha` command's change would leave the card with this id with a
    /// side, its front or its back, with neither text, an image nor a sound,
    /// so it wasn't made.
    case sideLeftBlank(Int64)
    /// A `ficha` command asked to take the image or the sound, as the kind
    /// says, off a side of the card with this id, and that side has none.
    case noFileOnSide(Int64, FileKind, CardSide)
    /// There's no card with this id: it was deleted, or it never existed.
    case cardNotFound(Int64)
    /// The card with this id isn't due yet, so it can't be reviewed.
    case cardNotDue(Int64)
    /// The card with this id isn't one of the cards its appearance brought,
    /// so its answer from a card notification can't be recorded.
    case cardNotInAppearance(Int64)
    /// A placement was recorded as an answer to the card with this id, and
    /// refused: only an import places a card, as it comes in.
    case placementIsNotAnAnswer(Int64)
    /// The card with this id is flagged, so it waits in its deck: it can't be
    /// answered or flagged again until it's fixed.
    case cardFlagged(Int64)
    /// The card with this id isn't flagged, so there's no flag to fix or take
    /// off: it was already fixed, or it was never flagged.
    case cardNotFlagged(Int64)
    /// The card with this id is set aside on its own, which the engine keeps
    /// as its burial, so it can't be answered, flagged or set aside again,
    /// nor fixed with `ficha fix`, until it's put back. The Cards window
    /// edits it all the same.
    case cardBuried(Int64)
    /// The card with this id isn't set aside on its own, so it can't be put
    /// back: it never was, or it was put back, or only its decks are set
    /// aside.
    case cardNotBuried(Int64)
    /// The card with this id is set aside by these decks, every deck it's
    /// in, since it stays in reviews while any of them isn't set aside
    /// (#622), and a deck takes nothing from another (ADR 0052), so it can't
    /// be answered until one of them is no longer set aside. Everything else
    /// treats it as a card in Lucas's reviews.
    case cardSetAside(Int64, decks: [String])
    /// The card with this id was to be taken out of this deck, the only one
    /// it's in, which would leave it in none, so nothing changed: a card is
    /// in one deck at least, its home (#622).
    case cardInOneDeck(Int64, deck: String)
    /// What Lucas gave a tag, a deck or a user type as its emoji isn't one
    /// emoji: a word, two emoji, a letter or nothing.
    case notOneEmoji
    /// What Lucas gave a deck as its description is longer than
    /// `Deck.longestDescription`, so nothing changed (ADR 0044).
    case descriptionTooLong
    /// The tag with this name was to be renamed, or moved, inside itself or
    /// inside a tag inside it, which would make the tree loop (ADR 0021), so
    /// nothing changed.
    case tagInsideItself(String)
    /// A tag was to be renamed to a name with no level, blank or only `::`,
    /// so nothing changed.
    case blankTagName
    /// The tag with this name was to be moved among the pinned tags, and it
    /// isn't pinned, as when another device unpinned it meanwhile, so nothing
    /// moved.
    case tagNotPinned(String)
    /// A deck was to be made, or cards moved to one, with a name with no
    /// level, blank or only `::`, so nothing changed.
    case blankDeckName
    /// A deck was to be made, or cards moved to one, or a folder named, with
    /// a name whose top level is this one, one of the names Default goes by,
    /// so nothing changed: Default is a deck of its own, in no folder.
    case defaultDeckName(String)
    /// A deck was to be moved to a folder, or a folder renamed or deleted,
    /// which would give a deck this whole name, another deck's, so nothing
    /// changed: the two would join (ADR 0052).
    case deckNameTaken(String)
    /// A folder was to be named with a name with no level, blank or only
    /// `::`, so nothing changed.
    case blankFolderName
    /// A folder was to be named with this name, which has more than one
    /// level, as a folder holds decks and no other folder (ADR 0052), so
    /// nothing changed.
    case folderNameWithLevels(String)
    /// The deck with this whole name was to leave its folder, moved out of
    /// it or with its folder deleted, and it has more than one level past
    /// the folder, so it would make a folder of its second level, so nothing
    /// changed: the user renames it first (ADR 0052).
    case deckWithLevelsLeavingFolder(String)
    /// The deck with this whole name was to leave its folder, moved out of
    /// it or with its folder deleted, and its name past the folder is one of
    /// the names Default goes by, so nothing changed: the user renames it
    /// first.
    case deckNamedAsDefaultLeavingFolder(String)
    /// Default was to be renamed, moved or deleted, which it never is: it
    /// holds the cards no other deck does. Nothing changed.
    case defaultDeckStays
    /// The deck with this name was to be renamed, moved or deleted, and it
    /// isn't there, as when another device renamed or deleted it meanwhile,
    /// so nothing changed.
    case deckNotFound(String)
    /// A user type was to be made or renamed with a blank name, so nothing
    /// changed.
    case blankTypeName
    /// A user type was to be made or renamed with this name, which one of
    /// the four types Ficha comes with goes by, its raw value or its name as
    /// the app shows it, so nothing changed.
    case builtInTypeName(String)
    /// A user type was to be made or renamed with the name of another, this
    /// one, ignoring case and accents, so nothing changed.
    case typeNameTaken(String)
    /// A user type was to be renamed, given an emoji or given to a card, and
    /// it was deleted meanwhile, as on another device, so nothing changed.
    case userTypeNotFound
    /// The card with this id changed outside the review panel, as the Cards
    /// window or a `ficha` command can change it, so ⌘Z can't undo what Lucas
    /// did with it.
    case cannotUndo(Int64)
    /// The review log of the card with this id has an entry the scheduler
    /// can't follow, as `SchedulingError.unexpectedReviewLog` says, so it
    /// isn't known where the card stands. The engine logs it.
    case unreadableReviewLog(Int64)
    /// fsrs-rs, which works out when cards are due, failed, which it never
    /// should. The engine logs why.
    case schedulerFailed
    /// SQLite couldn't open, read or write the database. The engine logs why.
    case storage
    /// There's no copy with this name in the Backups folder, so it can't be
    /// restored or moved to the Trash: it was, or it was moved by hand.
    case copyNotFound(String)
    /// A newer version of Ficha migrated the copy with this name, so this one
    /// refuses to restore it, as it refuses such a database.
    case copyMigratedByNewerVersion(String)
    /// A copy in the Backups folder couldn't be listed, named, moved or
    /// removed, or the images and sounds the copies share couldn't be kept
    /// or weighed. The engine logs why.
    case backupsFolder
    /// What came in for a side of a card, dragged or pasted, isn't an image
    /// the system can read.
    case notAnImage
    /// What came in for a side of a card, dragged or pasted, holds no sound
    /// the system can read, as an image or a video without sound.
    case notASound
    /// A sound that came in for a side of a card couldn't be converted, past
    /// reading it: the temporary files it converts through couldn't be
    /// written or read, or what the system wrote isn't laid out as Ficha
    /// expects. The engine logs why.
    case soundConversion
    /// The file with this name, dragged or pasted for a side of a card, or
    /// given by a `ficha` command, as its image or its sound, couldn't be
    /// read. The engine logs why.
    case unreadableFileForSide(String)
    /// A `ficha` command gave a side of a card the file at this path on the
    /// Mac, and there's none there.
    case noSuchFile(String)
    /// A `ficha` command gave a side of a card the file with this name from
    /// outside the Downloads folder, the only one the `ficha` CLI's sandbox
    /// lets it read (ADR 0018).
    case fileNotInDownloads(String)
    /// A `ficha` command gave a side of a card the file with this name, or
    /// the sound Ficha holds by it, as its image, and it isn't an image the
    /// system can read.
    case fileNotAnImage(String)
    /// A `ficha` command gave a side of a card the file with this name, or
    /// the image Ficha holds by it, as its sound, and it holds no sound the
    /// system can read.
    case fileNotASound(String)
    /// A `ficha` command gave a side of a card the file with this name to put
    /// on it, and it's neither an image nor a sound the system can read.
    case notAnImageOrSound(String)
    /// A `ficha` command gave a side of a card the image or the sound with
    /// this name, and Ficha holds none by it: it was mistyped, or no card
    /// uses it any more.
    case noFileNamed(String)
    /// An image in the Images folder couldn't be read, saved, brought back
    /// from the Backups folder or removed, or isn't there. The engine logs
    /// why.
    case imagesFolder
    /// A sound in the Sounds folder couldn't be read, saved, brought back
    /// from the Backups folder or removed, or isn't there. The engine logs
    /// why.
    case soundsFolder
    /// The deck's `.ficha` with this name can't come in, for the reason the
    /// problem gives, so nothing was read from it.
    case unreadableFile(String, DeckFileProblem)
    /// The file with this name couldn't be written, so the deck's cards
    /// weren't exported to it. The engine logs why.
    case unwritableFile(String)
    /// The file of the one of Ficha's decks with this name, its name past
    /// its folder, as "Pinturas", isn't in the app, which comes with it, so
    /// it can't be added: the copy of the app is damaged, and installing it
    /// again brings the file back.
    case fichaDeckMissing(String)
    /// The text file with this name, which Import Cards… was given, brings no
    /// card, for the reason the problem gives, so nothing was read from it
    /// (#674).
    case unreadableCardsFile(String, CardsTextProblem)
    /// The text pasted into Import Cards… brings no card, for the reason the
    /// problem gives (#674).
    case unreadablePastedCards(PastedCardsProblem)
}

extension EngineError: LocalizedError {
    public var errorDescription: String? {
        String(localized: message)
    }

    /// The message, whose key is its English text with its format
    /// specifiers, as the String Catalogs key it.
    var message: LocalizedStringResource {
        switch self {
        case .migratedByNewerVersion:
            LocalizedStringResource(
                """
                A newer version of Ficha changed the database, and this version won't open it, so as not to \
                damage your cards. Open it with the version that changed it, or a newer one.
                """
            )
        case .blankSideOnNewCard(let position):
            LocalizedStringResource(
                "Card [\(position)] has a blank front or back: give each side text, an image or a sound.")
        case .sideLeftBlank(let id):
            LocalizedStringResource(
                """
                That would leave card \(id) with a blank front or back, so nothing changed: give each side text, \
                an image or a sound.
                """
            )
        case .noFileOnSide(let id, .image, .front):
            LocalizedStringResource(
                """
                Card \(id) has no image on its front, so there's none to take off. `ficha cards` names each \
                side's image and sound.
                """
            )
        case .noFileOnSide(let id, .image, .back):
            LocalizedStringResource(
                """
                Card \(id) has no image on its back, so there's none to take off. `ficha cards` names each \
                side's image and sound.
                """
            )
        case .noFileOnSide(let id, .sound, .front):
            LocalizedStringResource(
                """
                Card \(id) has no sound on its front, so there's none to take off. `ficha cards` names each \
                side's image and sound.
                """
            )
        case .noFileOnSide(let id, .sound, .back):
            LocalizedStringResource(
                """
                Card \(id) has no sound on its back, so there's none to take off. `ficha cards` names each \
                side's image and sound.
                """
            )
        case .cardNotFound(let id):
            LocalizedStringResource(
                "There's no card with the id \(id): it was deleted, or it never existed. Check the card's id.")
        case .cardNotDue(let id):
            LocalizedStringResource(
                """
                Card \(id) isn't due yet, so it can't be reviewed. Close the review panel and open “Review now” \
                again.
                """
            )
        case .cardNotInAppearance(let id):
            LocalizedStringResource(
                """
                Card \(id) isn't one of the cards its appearance brought, so its answer wasn't recorded. \
                Report it.
                """
            )
        case .placementIsNotAnAnswer(let id):
            LocalizedStringResource(
                """
                Card \(id) can't be placed as an answer: only an import places a card. Nothing was recorded. \
                Report it.
                """
            )
        case .cardFlagged(let id):
            LocalizedStringResource(
                """
                Card \(id) is flagged: it waits in its deck to be fixed. Close the review panel and open “Review \
                now” again.
                """
            )
        case .cardNotFlagged(let id):
            LocalizedStringResource(
                """
                Card \(id) isn't flagged, so there's nothing to fix: it was already fixed, or it was never \
                flagged. Check the card's id.
                """
            )
        case .cardBuried(let id):
            LocalizedStringResource(
                "Card \(id) is set aside. To bring it back, choose Put Back on it in the Cards window.")
        case .cardNotBuried(let id):
            LocalizedStringResource(
                "Card \(id) isn't set aside on its own, so there's nothing to put back. Check the card's id.")
        case .cardSetAside(let id, let decks) where decks.count == 1:
            LocalizedStringResource(
                """
                Card \(id) is set aside with the deck “\(Deck.shownName(decks[0]))”. To bring it back, untick \
                Set Aside on that deck in the Cards window.
                """
            )
        case .cardSetAside(let id, let decks):
            LocalizedStringResource(
                """
                Card \(id) is set aside with the decks \(quotedList(decks.map(Deck.shownName))). To bring it \
                back, untick Set Aside on one of them in the Cards window.
                """
            )
        case .cardInOneDeck(let id, let deck):
            LocalizedStringResource(
                """
                Card \(id) is in no deck but “\(Deck.shownName(deck))”, so it can't leave it, and nothing changed. \
                Put it in another deck first, or move it to another deck instead.
                """
            )
        case .notOneEmoji:
            LocalizedStringResource("That isn't one emoji. Pick just one, or leave the field empty for none.")
        case .descriptionTooLong:
            LocalizedStringResource(
                "A deck's description can't be longer than 160 characters, so nothing changed. Shorten it.")
        case .tagInsideItself(let tag):
            LocalizedStringResource(
                """
                “\(TagPath.shown(tag))” can't go inside itself, or inside a tag inside it, so nothing changed. \
                Pick a tag outside it.
                """
            )
        case .blankTagName:
            LocalizedStringResource(
                """
                A tag needs a name, so nothing changed. Write one, with “::” between a tag and a tag inside it, \
                as in “economía::Argentina”.
                """
            )
        case .tagNotPinned(let tag):
            LocalizedStringResource(
                """
                “\(TagPath.shown(tag))” isn't pinned, maybe since another of your devices unpinned it, so nothing \
                moved. Pin it first.
                """
            )
        case .blankDeckName:
            LocalizedStringResource(
                """
                A deck needs a name, so nothing changed. Write one.
                """
            )
        case .defaultDeckName(let name):
            LocalizedStringResource(
                """
                “\(name)” is Default's name, and Default holds the cards no other deck does, so nothing changed. \
                To move cards there, pick Default; to make a deck, write another name.
                """
            )
        case .deckNameTaken(let deck):
            LocalizedStringResource(
                """
                There's a deck “\(Deck.shownName(deck))” already, so nothing changed. Rename one of the two \
                first, then try again.
                """
            )
        case .blankFolderName:
            LocalizedStringResource("A folder needs a name, so nothing changed. Write one.")
        case .folderNameWithLevels(let name):
            LocalizedStringResource(
                """
                “\(Deck.shownName(name))” can't name a folder, since a folder holds decks and no other folder, \
                so nothing changed. Write a name without “::”.
                """
            )
        case .deckWithLevelsLeavingFolder(let deck):
            LocalizedStringResource(
                """
                “\(Deck.titleInFolder(of: deck))” has more than one level past its folder, so nothing changed. \
                Rename it first, then take it out of the folder.
                """
            )
        case .deckNamedAsDefaultLeavingFolder(let deck):
            LocalizedStringResource(
                """
                Out of its folder, “\(Deck.shownName(deck))” would take Default's name, so nothing changed. \
                Rename it first, then take it out of the folder.
                """
            )
        case .defaultDeckStays:
            LocalizedStringResource(
                """
                Default holds the cards no other deck does, so it can't be renamed, moved or deleted, and nothing \
                changed. To go on, make a deck of your own and move Default's cards there.
                """
            )
        case .deckNotFound(let deck):
            LocalizedStringResource(
                """
                The deck “\(Deck.shownName(deck))” isn't there any more, maybe since another of your devices \
                renamed or deleted it, so nothing changed. Look for it among your decks under its new name, or \
                pick another.
                """
            )
        case .blankTypeName:
            LocalizedStringResource("A type needs a name, so nothing changed. Write one.")
        case .builtInTypeName(let name):
            LocalizedStringResource(
                """
                “\(name)” is one of the types Ficha comes with, so nothing changed. Pick that type, or write \
                another name.
                """
            )
        case .typeNameTaken(let name):
            LocalizedStringResource(
                """
                You already have a type named “\(name)”, so nothing changed. Pick that type, or write another \
                name.
                """
            )
        case .userTypeNotFound:
            LocalizedStringResource(
                """
                That type was deleted meanwhile, maybe on another of your devices, so nothing changed. Pick \
                another type.
                """
            )
        case .cannotUndo(let id):
            LocalizedStringResource(
                """
                Card \(id) changed outside the review panel, so ⌘Z can't undo it. Close the review panel and open \
                “Review now” again.
                """
            )
        case .unreadableReviewLog(let id):
            LocalizedStringResource(
                """
                Ficha can't make sense of the review log of card \(id), so it doesn't know when the card is \
                due. Your cards are still saved: report it.
                """
            )
        case .schedulerFailed:
            LocalizedStringResource(
                """
                Ficha couldn't work out when your cards are due. Your cards are still saved: try again, and if \
                it keeps happening, report it.
                """
            )
        case .storage:
            LocalizedStringResource(
                "Ficha couldn't read or save its database. Try again, and if it keeps happening, report it.")
        case .copyNotFound(let name):
            LocalizedStringResource(
                """
                There's no copy named “\(name)” in Ficha's Backups folder: it was moved or deleted. Check which \
                copies are there.
                """
            )
        case .copyMigratedByNewerVersion(let name):
            LocalizedStringResource(
                """
                A newer version of Ficha saved the copy “\(name)”, and this version won't restore it, so as \
                not to damage your cards. Restore it with that version, or a newer one.
                """
            )
        case .backupsFolder:
            LocalizedStringResource(
                """
                Ficha couldn't read or change its Backups folder. Check that the disk has room and try again, \
                and if it keeps happening, report it.
                """
            )
        case .notAnImage:
            LocalizedStringResource(
                """
                That isn't an image Ficha can read. Drag or paste a picture instead, such as a JPEG or a PNG.
                """
            )
        case .notASound:
            LocalizedStringResource(
                """
                That holds no sound Ficha can read. Drag or paste a sound or a video with sound instead, such as \
                an MP3, an M4A or a MOV.
                """
            )
        case .soundConversion:
            LocalizedStringResource(
                """
                Ficha read the sound but couldn't convert it. Check that the disk has room and try again, and if \
                it keeps happening, report it.
                """
            )
        case .unreadableFileForSide(let name):
            LocalizedStringResource(
                """
                Ficha couldn't read “\(name)”. Check that the file is still there and that you can open it, and \
                try again.
                """
            )
        case .noSuchFile(let path):
            LocalizedStringResource(
                """
                There's no file at “\(path)”. Check the path: a path that doesn't start with / or ~ starts from \
                the folder the command runs in.
                """
            )
        case .fileNotInDownloads(let name):
            LocalizedStringResource(
                """
                Ficha reads files only from your Downloads folder, and “\(name)” isn't in it. Copy the file to \
                Downloads, and give its path there.
                """
            )
        case .fileNotAnImage(let name):
            LocalizedStringResource(
                """
                “\(name)” isn't an image Ficha can read. Give a picture as a side's image instead, such as a \
                JPEG or a PNG, and a sound as its sound.
                """
            )
        case .fileNotASound(let name):
            LocalizedStringResource(
                """
                “\(name)” holds no sound Ficha can read. Give a sound or a video with sound as a side's sound \
                instead, such as an MP3, an M4A or a MOV, and a picture as its image.
                """
            )
        case .notAnImageOrSound(let name):
            LocalizedStringResource(
                """
                “\(name)” isn't an image or a sound Ficha can read. Give a picture instead, such as a JPEG or a \
                PNG, or a sound or a video with sound, such as an MP3, an M4A or a MOV.
                """
            )
        case .noFileNamed(let name):
            LocalizedStringResource(
                """
                Ficha holds no image or sound named “\(name)”. Give its name as `ficha cards` prints it, or the \
                path of a file on the Mac.
                """
            )
        case .imagesFolder:
            LocalizedStringResource(
                """
                Ficha couldn't read or save an image in its Images folder. Check that the disk has room and try \
                again, and if it keeps happening, report it.
                """
            )
        case .soundsFolder:
            LocalizedStringResource(
                """
                Ficha couldn't read or save a sound in its Sounds folder. Check that the disk has room and try \
                again, and if it keeps happening, report it.
                """
            )
        case .unreadableFile(let name, let problem):
            problem.message(forFileNamed: name)
        case .unwritableFile(let name):
            LocalizedStringResource(
                """
                Ficha couldn't save “\(name)”. Check that the disk has room and that you can save in that \
                folder, or choose another one, and try again.
                """
            )
        case .fichaDeckMissing(let name):
            LocalizedStringResource(
                """
                This copy of Ficha is missing the deck “\(name)”, so it can't be added. Install Ficha again, then \
                add it.
                """
            )
        case .unreadableCardsFile(let name, let problem):
            problem.message(forFileNamed: name)
        case .unreadablePastedCards(let problem):
            problem.message
        }
    }
}

extension DeckFileProblem {
    /// What happened to the file named `name`, and what to do about it.
    fileprivate func message(forFileNamed name: String) -> LocalizedStringResource {
        switch self {
        case .cannotOpen:
            LocalizedStringResource("Ficha couldn't open “\(name)”. Check that the file is still there, and try again.")
        case .notADeckFile:
            LocalizedStringResource(
                """
                Ficha opens a deck's .ficha file, and “\(name)” isn't one. Ask whoever sent it for the deck's \
                .ficha file, and open that.
                """
            )
        case .damagedDeckFile:
            LocalizedStringResource(
                """
                Ficha couldn't read the deck in “\(name)”: the file may be damaged. Ask whoever sent it for the \
                deck again, and open that.
                """
            )
        }
    }
}

extension CardsTextProblem {
    /// What happened to the text file named `name`, and what to do about it.
    fileprivate func message(forFileNamed name: String) -> LocalizedStringResource {
        switch self {
        case .cannotOpen:
            LocalizedStringResource("Ficha couldn't open “\(name)”. Check that the file is still there, and try again.")
        case .notUTF8:
            LocalizedStringResource(
                """
                “\(name)” isn't saved as UTF-8 text, which Ficha reads. In Excel, save it as CSV UTF-8 (Comma \
                delimited); in Numbers or another app, export it as CSV in Unicode (UTF-8). Then import that file.
                """
            )
        case .empty:
            LocalizedStringResource(
                """
                “\(name)” holds no text. Choose a file with a card on each line, its front and its back separated by \
                a tab, a comma or a semicolon.
                """
            )
        case .noTwoColumns:
            LocalizedStringResource(
                """
                No line of “\(name)” has a front and a back. Put a card on each line, its front and its back \
                separated by a tab, a comma or a semicolon, and try again.
                """
            )
        case .unreadableHeaders:
            LocalizedStringResource(
                """
                Ficha couldn't read the lines at the top of “\(name)” that start with #. Fix them or take them out, \
                and try again.
                """
            )
        }
    }
}

extension PastedCardsProblem {
    /// What happened to the pasted text, and what to do about it.
    fileprivate var message: LocalizedStringResource {
        switch self {
        case .empty:
            LocalizedStringResource(
                """
                There's no text to paste. Copy the rows of a spreadsheet, or lines with a front and a back \
                separated by a tab, a comma or a semicolon, and paste again.
                """
            )
        case .noTwoColumns:
            LocalizedStringResource(
                """
                No line of the pasted text has a front and a back. Put a card on each line, its front and its back \
                separated by a tab, a comma or a semicolon, and paste again.
                """
            )
        case .unreadableHeaders:
            LocalizedStringResource(
                """
                Ficha couldn't read the lines at the top of the pasted text that start with #. Fix them or take \
                them out, and paste again.
                """
            )
        }
    }
}

extension EngineError {
    /// `name` in quotes, like “ética”: a text of its own in the String
    /// Catalogs, added by hand as a message is, since a message takes a list
    /// of names as one value, whose quotes are then the catalog's.
    static func quotedName(_ name: String) -> LocalizedStringResource {
        LocalizedStringResource("“\(name)”")
    }
}

/// `names`, each in quotes (`EngineError.quotedName`), listed as the locale
/// lists them, like “ética” and “filosofía”.
private func quotedList(_ names: [String]) -> String {
    names.map { String(localized: EngineError.quotedName($0)) }.formatted(.list(type: .and))
}

extension EngineError {
    /// The engine's error for an answer to the card with this id that the
    /// card's standing refused.
    init(refused answer: RefusedAnswer, cardID: Int64) {
        self =
            switch answer {
            case .notDue: .cardNotDue(cardID)
            case .notAnAnswer: .placementIsNotAnAnswer(cardID)
            }
    }
}
