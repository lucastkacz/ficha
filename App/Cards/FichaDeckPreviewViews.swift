import FichaCore
import FichaData
import SwiftUI

// One of Ficha's decks seen whole before it's added (#598), as the desktop
// mock draws it: its cards as tiles, in its file's order, as an added deck's
// grid draws them but with no dot, and the card chosen among them, whole,
// with nothing to edit. The Cards window draws the grid in the middle pane,
// under the deck's head, and the card in the detail; the Welcome page's
// preview draws both side by side, at the page's size
// (`App/WelcomePage.swift`, #640). `FichaDeckPreview`, in FichaData, decides
// what they show. Import Cards…'s sheet draws a text's cards with them too,
// before they come in, those the user already has dimmed (#674,
// `ImportCardsSheet.swift`).

/// The cards of one of Ficha's decks not added, as tiles at the app's size,
/// as many a row as fit, each its front's picture or else its text, with
/// its formatting (#644), the chosen one ringed in the accent color. A click
/// chooses a tile, and the arrow keys move the choice while the grid has the
/// keyboard, which a click gives it, as does its appearing when it
/// `takesFocus`. The tiles read their
/// pictures from the deck's file, which holds them in memory, as an added
/// deck's tiles read theirs. It doesn't scroll: what holds it does. In
/// Import Cards…'s sheet, a card the user already has is dimmed, with "You
/// already have it" under its tile (#674).
struct FichaDeckGrid: View {
    /// The cards as tiles, in their order.
    let tiles: [FichaDeckPreview.Tile]
    /// The chosen card's place, or nil while none is.
    let chosenIndex: Int?
    /// What reads the tiles' pictures.
    let images: CardsWindowState.TileImages
    /// What VoiceOver names the grid.
    let label: Text
    /// The places of the cards the user already has, which it dims.
    var yours: Set<Int> = []
    /// Whether the grid takes the keyboard as it appears, so the arrow keys
    /// move the choice at once: in the Welcome page's preview, which opens in
    /// the page in place of the decks (#640), and not in the Cards window,
    /// whose grid a click gives it, as an added deck's grid.
    let takesFocus: Bool
    /// Chooses the card at a place in the file.
    let choose: (Int) -> Void
    /// Moves the choice as an arrow key says, the tiles laid out a number a
    /// row.
    let move: (CardsWindowState.TileMove, Int) -> Void
    /// The width the grid lays its tiles out in.
    @State private var width: CGFloat = 0
    /// The thumbnails of the tiles' pictures.
    @State private var thumbnails = TileThumbnails()
    @FocusState private var isFocused: Bool
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.appSize) private var appSize

    /// The grid of `preview`, one of Ficha's decks not added.
    init(
        preview: FichaDeckPreview, takesFocus: Bool = false, choose: @escaping (Int) -> Void,
        move: @escaping (CardsWindowState.TileMove, Int) -> Void
    ) {
        self.init(
            tiles: preview.tiles, chosenIndex: preview.chosenIndex, images: preview.tileImages,
            label: Text(
                "Cards in \(preview.deck.shownName), one of Ficha's decks",
                comment: """
                    What VoiceOver names the grid of one of Ficha's decks the user hasn't added, in the Cards \
                    window and the Welcome page's preview, with the deck's name.
                    """),
            takesFocus: takesFocus, choose: choose, move: move)
    }

    /// The grid of `tiles`, with the one at `chosenIndex` chosen, their
    /// pictures read by `images`, named `label` for VoiceOver, those at
    /// `yours` dimmed.
    init(
        tiles: [FichaDeckPreview.Tile], chosenIndex: Int?, images: CardsWindowState.TileImages, label: Text,
        yours: Set<Int> = [], takesFocus: Bool = false, choose: @escaping (Int) -> Void,
        move: @escaping (CardsWindowState.TileMove, Int) -> Void
    ) {
        self.tiles = tiles
        self.chosenIndex = chosenIndex
        self.images = images
        self.label = label
        self.yours = yours
        self.takesFocus = takesFocus
        self.choose = choose
        self.move = move
    }

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: appSize.tileWidth), spacing: CardSize.tileSpacing)],
            spacing: CardSize.tileSpacing
        ) {
            ForEach(tiles) { tile in
                // A file's images never change, so the tiles read theirs
                // once, whenever they read them.
                CardTile(
                    face: tile.face, front: tile.front, mark: nil, isSelected: chosenIndex == tile.id,
                    thumbnails: thumbnails, images: images, readAt: .distantPast,
                    thumbnailSide: thumbnailLongestSide(at: appSize), frontFormatting: tile.frontFormatting
                )
                .opacity(yours.contains(tile.id) ? 0.45 : 1)
                // Inside the tile, so a tile the user has stays the size of
                // the others in its row.
                .overlay(alignment: .bottom) {
                    if yours.contains(tile.id) {
                        Self.alreadyYours
                            .scaledFont(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.bottom, 8)
                    }
                }
                .onTapGesture {
                    isFocused = true
                    choose(tile.id)
                }
                .accessibilityAction {
                    choose(tile.id)
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { geometry in
            geometry.size.width
        } action: { width in
            self.width = width
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .focusable(interactions: .edit)
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
            move(tileMove(for: press.key), appSize.tilesPerRow(width: width))
            return .handled
        }
        .task {
            if takesFocus {
                isFocused = true
            }
        }
    }

    /// "You already have it", under a card's tile, and under the card shown
    /// whole, in Import Cards…'s sheet.
    static var alreadyYours: Text {
        Text(
            "You already have it",
            comment: """
                In the Cards window's Import Cards… sheet, under a card's tile, dimmed, and under the card shown \
                whole: the user already has a card with that front, so it doesn't come in.
                """)
    }

    /// Where the arrow key `key` moves the choice: up and down by a row, and
    /// the side arrows backward and forward in the layout's direction, as in
    /// an added deck's grid.
    private func tileMove(for key: KeyEquivalent) -> CardsWindowState.TileMove {
        if key == .upArrow {
            return .up
        }
        if key == .downArrow {
            return .down
        }
        let pointsForward = (key == .rightArrow) == (layoutDirection == .leftToRight)
        return pointsForward ? .forward : .backward
    }
}

/// A card of one of Ficha's decks not added, whole, in a box of its own, as
/// the mock draws it: its front, its image above its text when it has both,
/// then a line, and its back the same way, at the app's size, each side's
/// text with its formatting, drawn as the Cards window's detail draws an
/// added card's (`SideText`, #644), a plain back in the secondary color, as
/// the mock draws it, scrolling when it's taller than its place. It offers
/// nothing to do with it: the card isn't the user's until Add Deck…. The
/// Statistics window shows the card the user chose the same way, one of
/// theirs, read-only (#683), whose Open in Cards, under it, is the window's.
struct FichaDeckCardView: View {
    /// What a side shows: its image, its text and its text's formatting.
    struct Side {
        let image: ImageName?
        let text: String
        let formatting: Formatting?
    }

    let front: Side
    let back: Side
    /// The space around the box: the Cards window's detail's, or none in the
    /// Welcome page's preview, whose page has its own.
    var margin: CGFloat = 20
    /// The tallest a side's image shows, at 100%: the Cards window's detail's,
    /// or less in the Welcome page's preview, so a card fits whole beside the
    /// grid (#640).
    var imageHeight: CGFloat = 320
    /// The image named a name on the card's sides, as the file holds it, or
    /// as Ficha keeps it, for one of the user's cards.
    let image: (ImageName) -> Result<Data, EngineError>?
    @Environment(\.appSize) private var appSize

    /// The card `card`, of one of Ficha's decks not added.
    init(
        card: CardContent, margin: CGFloat = 20, imageHeight: CGFloat = 320,
        image: @escaping (ImageName) -> Result<Data, EngineError>?
    ) {
        front = Side(image: card.frontImage, text: card.front, formatting: card.textFormatting(on: .front))
        back = Side(image: card.backImage, text: card.back, formatting: card.textFormatting(on: .back))
        self.margin = margin
        self.imageHeight = imageHeight
        self.image = image
    }

    /// The user's card `card`, as the Statistics window shows the one chosen.
    init(
        card: Card, margin: CGFloat = 20, imageHeight: CGFloat = 320,
        image: @escaping (ImageName) -> Result<Data, EngineError>?
    ) {
        front = Side(image: card.frontImage, text: card.front, formatting: card.textFormatting(on: .front))
        back = Side(image: card.backImage, text: card.back, formatting: card.textFormatting(on: .back))
        self.margin = margin
        self.imageHeight = imageHeight
        self.image = image
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let name = front.image {
                    SideImage(image: image(name), maximumHeight: appSize.scaled(imageHeight))
                }
                if !front.text.isEmpty {
                    SideText(text: front.text, formatting: front.formatting, style: .title3)
                }
                Divider()
                if let name = back.image {
                    SideImage(image: image(name), maximumHeight: appSize.scaled(imageHeight))
                }
                // A formatted back draws as the review panel draws it, its
                // own colors where its runs name one and the text's color
                // elsewhere; a plain one in the secondary color, as the mock.
                SideText(text: back.text, formatting: back.formatting, style: .body)
                    .foregroundStyle(back.formatting == nil ? HierarchicalShapeStyle.secondary : .primary)
            }
            .textSelection(.enabled)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(.fill.quaternary, in: .rect(cornerRadius: 12))
            .padding(margin)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
