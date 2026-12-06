import AppKit
import FichaCore
import FichaData
import ImageIO
import SwiftUI

/// The Cards window's grid, in the middle pane, as the desktop mock draws it
/// (#536): the cards the sidebar chose, narrowed by the search, as tiles in
/// the order the state lists them, under a legend of their dots, as many a
/// row as fit the pane at the app's size, which grows the tiles with their
/// text and pictures, so fewer fit a row (#605, ADR 0056). A tile shows its
/// front's picture, filling it, or else its front's text, centered, with a
/// dot for where its card stands:
/// green once Lucas met it, orange while it's due, and none while it's new,
/// whose tile is dimmed; and a card he set aside on its own is dimmed
/// further, with an eye crossed out in the dot's place (#539)
/// (`CardsWindowGrid.swift` decides which). Lucas
/// selects tiles as in Photos and the Finder, and the state decides what
/// each click and key selects: a click selects one, a ⌘-click adds one or
/// takes it out, a Shift-click selects the run from the last one clicked, a
/// click between the tiles selects none, the arrow keys move the selection,
/// with Shift extending the run, and Edit › Select All, ⌘A, selects every
/// tile, all while the grid has the keyboard, which a click gives it. He
/// drags a tile onto a deck in the sidebar, with the other selected ones
/// when it's one of them, as Change Deck… moves them (`SidebarDrops.swift`),
/// and the state says what the drag carries.
struct CardGrid: View {
    @Binding var state: CardsWindowState
    /// Whether the grid has the keyboard, for the arrow keys and Select All.
    let isFocused: FocusState<Bool>.Binding
    /// The width the grid lays its tiles out in.
    @State private var width: CGFloat = 0
    /// The thumbnails of the tiles' pictures, which the tiles make as they
    /// appear, and keep while there's room.
    @State private var thumbnails = TileThumbnails()
    @Environment(\.layoutDirection) private var layoutDirection
    /// The app's one size (ADR 0056), which the window sets.
    @Environment(\.appSize) private var appSize

    /// How many tiles a row the grid lays out, which the arrow keys go up
    /// and down by: as many of their least width, as the mock's, at the card
    /// size, as fit, as SwiftUI lays out an adaptive grid's columns.
    private var tilesPerRow: Int {
        appSize.tilesPerRow(width: width)
    }

    var body: some View {
        let tiles = state.tiles
        VStack(alignment: .leading, spacing: 0) {
            GridLegend(marks: state.legendMarks)
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 4)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(
                        // The grid shares out what's left of a row among
                        // its tiles.
                        columns: [GridItem(.adaptive(minimum: appSize.tileWidth), spacing: CardSize.tileSpacing)],
                        spacing: CardSize.tileSpacing
                    ) {
                        ForEach(tiles) { tile in
                            tileView(tile)
                        }
                    }
                    .onGeometryChange(for: CGFloat.self) { geometry in
                        geometry.size.width
                    } action: { width in
                        self.width = width
                    }
                    .padding(16)
                    // VoiceOver goes into the tiles as a group, named for
                    // whose cards they are, as the mock's grid is named.
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(accessibilityName)
                }
                // A click between the tiles selects none, as in the Finder: a
                // tile's own click takes precedence over this one.
                .contentShape(.rect)
                .onTapGesture {
                    isFocused.wrappedValue = true
                    state.clickBetweenTiles()
                }
                // The card Show Card or Add selected, or the arrow keys
                // moved to, which may be far down the grid.
                .onChange(of: state.cardToReveal, initial: true) {
                    guard let id = state.cardToReveal else { return }
                    proxy.scrollTo(id)
                    state.cardRevealed()
                }
            }
        }
        .focusable(interactions: .edit)
        .focused(isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
            state.moveSelection(
                move(for: press.key), tilesPerRow: tilesPerRow, extending: press.modifiers.contains(.shift))
            return .handled
        }
        // Edit › Select All, from the menu or by ⌘A, sent to the grid while
        // it has the keyboard: a text field or a text editor that has it, as
        // the search field or the editor's sides, selects its own text
        // instead.
        .onCommand(#selector(NSResponder.selectAll(_:))) {
            state.selectAllTiles()
        }
    }

    /// What VoiceOver names the grid: the cards of the deck the sidebar
    /// chose, by its whole name, or of the folder it chose, by its name
    /// (ADR 0052). The grid lists a deck's or a folder's cards alone, since
    /// tags and types left the window (#538), so the sidebar always chose
    /// one while it shows; Default's name stands for none.
    private var accessibilityName: String {
        if case .cards(.folder(let folder))? = state.sidebarItem {
            return String(
                localized: "Cards in the folder \(folder)",
                comment: "What VoiceOver names the Cards window's grid while it lists a folder's cards, with its name.")
        }
        guard let deck = state.selectedDeck, deck != Deck.defaultName else {
            return String(
                localized: "Cards in Default",
                comment: """
                    What VoiceOver names the Cards window's grid while it lists Default's cards, the deck of cards \
                    with no other.
                    """)
        }
        return String(
            localized: "Cards in \(TagPath.shown(deck))",
            comment: """
                What VoiceOver names the Cards window's grid while it lists a deck's cards, with the deck's whole \
                name, like “Idiomas › Inglés”.
                """)
    }

    /// The tile of `tile`, which a click selects, as the keys held down say,
    /// and Lucas drags onto a deck, with what the state says it drags.
    private func tileView(_ tile: CardsWindowState.Tile) -> some View {
        let isSelected = state.selection.contains(tile.id)
        let images = state.tileImages
        return CardTile(
            face: tile.face, front: tile.front, mark: tile.mark, isSelected: isSelected, thumbnails: thumbnails,
            images: images, readAt: state.now, thumbnailSide: thumbnailLongestSide(at: appSize),
            frontFormatting: tile.frontFormatting
        )
        .id(tile.id)
        .onTapGesture {
            click(tile.id)
        }
        .accessibilityAction {
            isFocused.wrappedValue = true
            state.clickTile(tile.id, .alone)
        }
        .draggable(SidebarDrag(dragged: state.draggedCards(from: tile.id)))
    }

    /// Selects the tile of the card `id` as a click with the keys Lucas
    /// holds down does: Shift selects the run, ⌘ adds it or takes it out.
    private func click(_ id: CardRow.ID) {
        let keys = NSEvent.modifierFlags
        let click: CardsWindowState.TileClick =
            keys.contains(.shift) ? .extending : keys.contains(.command) ? .adding : .alone
        isFocused.wrappedValue = true
        state.clickTile(id, click)
    }

    /// Where the arrow key `key` moves the selection: up and down by a row,
    /// and the side arrows backward and forward in the layout's direction,
    /// which lays the tiles out from the right in a language that reads
    /// that way.
    private func move(for key: KeyEquivalent) -> CardsWindowState.TileMove {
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

/// What the dots on the tiles say, above the grid, as the mock writes it,
/// and the flag and the set-aside mark too while a tile has them, as the
/// state says.
private struct GridLegend: View {
    let marks: [CardsWindowState.Tile.Mark]

    var body: some View {
        HStack(spacing: 12) {
            ForEach(marks, id: \.self) { mark in
                HStack(spacing: 4) {
                    if mark == .setAside {
                        SetAsideMark(size: 9)
                    } else if mark == .flagged {
                        FlaggedMark(size: 9)
                    } else {
                        Circle()
                            .fill(mark.legendColor)
                            .scaledFrame(width: 7, height: 7)
                    }
                    mark.name
                }
            }
        }
        .scaledFont(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}

/// A card's tile in the grid, four by three: its front's picture, filling
/// it, or else its front's text, with its formatting, or the word Sound for a
/// front with a sound alone, with its dot at its top corner, on the trailing
/// side, or its flag or the set-aside mark in its place; dimmed while it's
/// new, and further while it's set aside on its own, and ringed
/// with the accent color while it's selected. VoiceOver reads it as its
/// front, and where it stands. A picture's tile reads its image as it
/// appears, away from the main actor, and makes a thumbnail of it, which the
/// grid's `TileThumbnails` keeps while there's room, and the tile while it's
/// in sight; it reads it again each time the window reads the cards while it
/// couldn't show it, as while it's on its way from another device, and never
/// while it shows it, even once the grid let its thumbnail go. A tile of one
/// of Ficha's decks not added has no dot, mark or dimming, since its card
/// isn't the user's yet (`FichaDeckGrid`).
struct CardTile: View {
    /// A picture a tile shows, as it is.
    enum Picture {
        case shown(CGImage)
        /// Not read yet, which it is soon after the tile appears, or on its
        /// way from another device.
        case unread
        /// Not an image, or its file couldn't be read.
        case unreadable
    }

    /// What a tile reads its picture again for: its image, when the window
    /// last read the cards, and the longest side of its thumbnail, in
    /// pixels, which the app's size changes.
    nonisolated struct PictureRead: Equatable {
        let name: ImageName
        let readAt: Date
        let side: Int
    }

    /// What fills the tile.
    let face: CardsWindowState.Tile.Face
    /// The front's text, empty when it has none, which names the tile for
    /// VoiceOver.
    let front: String
    /// The formatting of the front's text, which a tile of its text shows
    /// it with, or nil when it has none.
    let frontFormatting: Formatting?
    /// Where the card stands, or nil for a card of one of Ficha's decks not
    /// added, which has no dot.
    let mark: CardsWindowState.Tile.Mark?
    let isSelected: Bool
    /// The thumbnails the grid's tiles made, which this one's picture comes
    /// from while they keep it.
    let thumbnails: TileThumbnails
    /// What reads the tile's image.
    let images: CardsWindowState.TileImages
    /// When the window last read the cards.
    let readAt: Date
    /// The longest side of the tile's thumbnail at the app's size, in pixels.
    let thumbnailSide: Int
    /// The picture the tile made of its image, by the image's name and its
    /// thumbnail's longest side, while it's in sight. It shows while the tile
    /// makes another at a new size.
    @State private var made: (name: ImageName, side: Int, picture: Picture)? = nil
    /// The radius of the tile's corners: a grid's tile's, or less for the
    /// small picture beside a card's name in the Statistics window's list
    /// (#683).
    let cornerRadius: CGFloat

    init(
        face: CardsWindowState.Tile.Face, front: String, mark: CardsWindowState.Tile.Mark?, isSelected: Bool,
        thumbnails: TileThumbnails, images: CardsWindowState.TileImages, readAt: Date, thumbnailSide: Int,
        frontFormatting: Formatting? = nil, cornerRadius: CGFloat = 12
    ) {
        self.cornerRadius = cornerRadius
        self.face = face
        self.front = front
        self.frontFormatting = frontFormatting
        self.mark = mark
        self.isSelected = isSelected
        self.thumbnails = thumbnails
        self.images = images
        self.readAt = readAt
        self.thumbnailSide = thumbnailSide
    }

    private var isNew: Bool {
        mark == .new
    }

    private var isSetAside: Bool {
        mark == .setAside
    }

    /// Whether the tile is dimmed: while its card is new, or set aside on
    /// its own, as the mock draws both on the fill, with no shadow.
    private var isDimmed: Bool {
        isNew || isSetAside
    }

    /// The tile's shadow: none while it's dimmed, and more while it's
    /// selected.
    private var shadowOpacity: Double {
        isDimmed ? 0 : isSelected ? 0.12 : 0.08
    }

    /// The style of a front's text on the tile: fainter while it's new, and
    /// fainter still while it's set aside on its own.
    private var textStyle: AnyShapeStyle {
        isSetAside ? AnyShapeStyle(.tertiary) : isNew ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }

    /// How much of a colored run's color shows on the tile, dimmed as
    /// `textStyle` dims the rest of its text: our own steps, near how macOS's
    /// secondary and tertiary label colors stand to its label color.
    private var colorOpacity: Double {
        isSetAside ? 0.3 : isNew ? 0.6 : 1
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius)
    }

    var body: some View {
        Color.clear
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .overlay {
                faceView
            }
            .background(isDimmed ? AnyShapeStyle(.fill.quaternary) : AnyShapeStyle(.background), in: shape)
            .clipShape(shape)
            .overlay(alignment: .topTrailing) {
                dot
            }
            .overlay {
                if isSelected {
                    shape.strokeBorder(.tint, lineWidth: 2)
                } else if !isDimmed {
                    shape.strokeBorder(.separator, lineWidth: 1)
                }
            }
            .shadow(color: .black.opacity(shadowOpacity), radius: isSelected ? 4 : 1.5, y: 1)
            .contentShape(shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(mark?.name ?? Text(verbatim: ""))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .task(id: pictureRead) {
                guard let pictureRead else { return }
                await makePicture(pictureRead)
            }
            .onDisappear {
                made = nil
            }
    }

    /// What the tile reads its picture for, while its face is one.
    private var pictureRead: PictureRead? {
        guard case .picture(let name) = face else { return nil }
        return PictureRead(name: name, readAt: readAt, side: thumbnailSide)
    }

    /// The picture of the image `name`: the one the tile made, or else the
    /// grid's thumbnail, or else that it isn't read yet.
    private func picture(named name: ImageName) -> Picture {
        if let made, made.name == name {
            return made.picture
        }
        return thumbnails.thumbnail(name, side: thumbnailSide).map(Picture.shown) ?? .unread
    }

    /// Makes the tile's picture for `read`, unless the tile shows that image
    /// already: the grid's thumbnail of its image while it keeps one, or else
    /// one made of the image, which the grid keeps; or that it can't be
    /// shown, or not yet.
    private func makePicture(_ read: PictureRead) async {
        if let made, made.name == read.name, made.side == read.side, case .shown = made.picture {
            return
        }
        if let thumbnail = thumbnails.thumbnail(read.name, side: read.side) {
            made = (name: read.name, side: read.side, picture: .shown(thumbnail))
            return
        }
        let thumbnail = await madeThumbnail(of: read.name, longestSide: read.side, readingWith: images)
        if case .made(let image, let cost) = thumbnail {
            thumbnails.keep(image, costing: cost, as: read.name, side: read.side)
        }
        // Out of sight, or read again, meanwhile.
        guard !Task.isCancelled else { return }
        switch thumbnail {
        case .made(let image, _):
            made = (name: read.name, side: read.side, picture: .shown(image))
        case .unreadable:
            made = (name: read.name, side: read.side, picture: .unreadable)
        case .onItsWay:
            made = (name: read.name, side: read.side, picture: .unread)
        }
    }

    /// What fills the tile.
    @ViewBuilder
    private var faceView: some View {
        switch face {
        case .picture(let name):
            switch picture(named: name) {
            case .shown(let image):
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .opacity(isSetAside ? 0.4 : isNew ? 0.7 : 1)
            case .unreadable:
                placeholder("photo.badge.exclamationmark")
            case .unread:
                placeholder("photo")
            }
        case .text(let text):
            // Centered, as the mock draws it: centered lines have no side
            // to start from, and SwiftUI gives each its text's own direction,
            // so an Arabic front reads from the right there too. A front with
            // formatting shows it, its colors dimmed with the rest of it.
            Group {
                if let frontFormatting {
                    FormattedSideText(
                        formatting: frontFormatting, style: .title3, isCentered: true, colorOpacity: colorOpacity)
                } else {
                    Text(text)
                        .cardFont(.title3)
                        .multilineTextAlignment(.center)
                }
            }
            .foregroundStyle(textStyle)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(10)
        case .sound:
            Label {
                soundWord
            } icon: {
                Image(systemName: "speaker.wave.2")
            }
            .foregroundStyle(.secondary)
            .padding(10)
        }
    }

    /// The word for a front with a sound alone, as the Cards window says it.
    private var soundWord: Text {
        Text("Sound", comment: "The Cards window, in place of a card's front that has only a sound.")
    }

    /// In place of a picture the tile can't show yet, or at all: the symbol
    /// `symbol`, on the fill a picture leaves.
    private func placeholder(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .scaledFont(.title2)
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.fill.quaternary)
    }

    /// The dot that says where the card stands, ringed with the window's
    /// background so it reads on a picture too: none for a new card, and the
    /// flag or the set-aside mark, on the same ring, for a flagged card or
    /// one set aside on its own.
    @ViewBuilder
    private var dot: some View {
        if isSetAside {
            SetAsideMark(size: 10)
                .padding(2)
                .background(.background, in: .circle)
                .padding(.top, 4)
                .padding(.trailing, 5)
        } else if mark == .flagged {
            FlaggedMark(size: 10)
                .padding(2)
                .background(.background, in: .circle)
                .padding(.top, 4)
                .padding(.trailing, 5)
        } else if let color = mark?.dotColor {
            Circle()
                .fill(color)
                .scaledFrame(width: 8, height: 8)
                .padding(2)
                .background(.background, in: .circle)
                .padding(.top, 6)
                .padding(.trailing, 7)
        }
    }

    /// What VoiceOver names the tile: its front's text, or, for a front
    /// without text, the word the Cards window says in its place.
    private var label: Text {
        switch face {
        case .text(let text):
            Text(verbatim: text)
        case .picture:
            front.isEmpty
                ? Text("Image", comment: "The Cards window, in place of a card's front that has an image and no text.")
                : Text(verbatim: front)
        case .sound:
            soundWord
        }
    }
}

extension CardsWindowState.Tile.Mark {
    /// Its name, in the legend above the grid, and for VoiceOver, a tile's.
    /// Due has a key of its own, since a language can word where a card
    /// stands apart from the detail's Due row, which says when it's due.
    fileprivate var name: Text {
        switch self {
        case .met:
            Text(
                "Met",
                comment: """
                    In the Cards window, above the grid of cards, and for VoiceOver, on a card's tile: the user met \
                    the card, and it isn't due.
                    """)
        case .due:
            Text(
                String(
                    localized: "grid.due", defaultValue: "Due",
                    comment: """
                        In the Cards window, above the grid of cards, and for VoiceOver, on a card's tile: the card \
                        is due.
                        """))
        case .new:
            Text(
                "New: waits its turn",
                comment: """
                    In the Cards window, above the grid of cards, and for VoiceOver, on a card's tile: the user \
                    hasn't met the card yet, which waits its turn in the queue of new cards.
                    """)
        case .setAside:
            Text(
                "Set aside",
                comment: """
                    In the Cards window, above the grid of cards, and for VoiceOver, on a card's tile: the user set \
                    the card aside on its own, out of their reviews until they put it back.
                    """)
        case .flagged:
            Text(
                "Flagged",
                comment: """
                    In the Cards window, above the grid of cards, and for VoiceOver, on a card's tile: the card is \
                    flagged, out of the user's reviews until they fix it.
                    """)
        }
    }

    /// The color of a tile's dot, or nil for none, as for a new card, and
    /// for a flagged card or one set aside on its own, which shows its mark
    /// instead.
    fileprivate var dotColor: Color? {
        switch self {
        case .met: .green
        case .due: .orange
        case .new, .setAside, .flagged: nil
        }
    }

    /// The color of its dot in the legend, which shows a new card's too.
    fileprivate var legendColor: AnyShapeStyle {
        dotColor.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.tertiary)
    }
}

/// The mark of a card set aside on its own, on its tile and in the legend:
/// an eye crossed out, as beside the card in its detail, at `size` points.
private struct SetAsideMark: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "eye.slash")
            .scaledFont(size: size, weight: .semibold)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }
}

/// The flag of a flagged card, on its tile and in the legend, as beside the
/// card in its detail, at `size` points. The tile isn't dimmed: the card waits
/// for Lucas to fix it (#540).
private struct FlaggedMark: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "flag.fill")
            .scaledFont(size: size, weight: .semibold)
            .foregroundStyle(.orange)
            .accessibilityHidden(true)
    }
}

/// The thumbnails of the grid's tiles, by their images' names and their
/// longest sides, which grow with the app's size, which the tiles make as they
/// appear (`madeThumbnail(of:longestSide:readingWith:)`), kept in an
/// `NSCache`, which lets go of some once they pass a hundred or 48 MB, a few
/// screens of tiles, and when the Mac runs short of memory, as Apple's
/// documentation of `NSCache` says. An image never changes once it's in,
/// named by its content (`ImageName`), so a thumbnail is never stale. Our
/// own: the cache's limits. A class, so the tiles fill it as they make
/// thumbnails, which changes nothing SwiftUI watches.
@MainActor
final class TileThumbnails {
    private let cache = NSCache<NSString, CGImage>()

    init() {
        cache.countLimit = 100
        cache.totalCostLimit = 48 * 1024 * 1024
    }

    /// The thumbnail of the image `name` whose longest side is `side`
    /// pixels, while the cache keeps it.
    func thumbnail(_ name: ImageName, side: Int) -> CGImage? {
        cache.object(forKey: Self.key(name, side: side))
    }

    /// Keeps `thumbnail`, of the image `name`, whose longest side is `side`
    /// pixels and whose pixels take `cost` bytes.
    func keep(_ thumbnail: CGImage, costing cost: Int, as name: ImageName, side: Int) {
        cache.setObject(thumbnail, forKey: Self.key(name, side: side), cost: cost)
    }

    /// The cache's key for the thumbnail of `name` whose longest side is
    /// `side` pixels.
    private static func key(_ name: ImageName, side: Int) -> NSString {
        "\(side)/\(name.rawValue)" as NSString
    }
}

/// The longest side of a tile's thumbnail at `size`, in pixels: a tile is
/// narrower than two of the least ones and the room between them, some 234
/// points at 100%, which a Retina display draws with twice the pixels, so 480
/// pixels times the size.
func thumbnailLongestSide(at size: CardSize) -> Int {
    Int(size.scaled(480))
}

/// What making a tile's thumbnail came to.
private nonisolated enum TileThumbnail {
    /// The thumbnail, with what its pixels take, in bytes.
    case made(CGImage, cost: Int)
    /// Not an image, or its file couldn't be read.
    case unreadable
    /// On its way from another device, so the tile shows without it.
    case onItsWay
}

/// The thumbnail of the image `name`, no longer than `longestSide` pixels,
/// read with `images`, away from the main actor: reading and decoding a photo
/// takes a while, while the window goes on answering. ImageIO makes it no
/// larger than a tile can be at the app's size, decoding
/// only what it needs, as Apple's "Image and Graphics Best Practices" (WWDC
/// 2018) advises for downsampling.
@concurrent
private func madeThumbnail(
    of name: ImageName, longestSide: Int, readingWith images: CardsWindowState.TileImages
) async -> sending TileThumbnail {
    switch images.image(name) {
    case .success(let data):
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else {
            return .unreadable
        }
        return .made(thumbnail, cost: thumbnail.bytesPerRow * thumbnail.height)
    case .failure:
        return .unreadable
    case nil:
        return .onItsWay
    }
}
