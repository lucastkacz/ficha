import AppKit
import FichaCore
import FichaData
import SwiftUI

/// The Welcome page, in a window of its own, the first time the real Ficha
/// opens on a Mac (ADR 0035, ADR 0052, ADR 0053, ADR 0055, #467, #597, #638,
/// #641, #651, ADR 0056, #664): it shows Ficha working, a card dropping from
/// its icon in the menu bar, says welcome, what Ficha is and how it works,
/// and where to look for the icon; then what each answer does, a card
/// hopping along the spans the scheduler gives; then offers Ficha's decks,
/// saying they come with it, by folder first and then a folder's decks (#651), and no longer those whose cards iCloud
/// brings meanwhile, or a deck of one's own, or Skip;
/// then How fast? for it; then asks whether Ficha opens at login, as
/// `AppOpening` says; and, after one of Ficha's decks, when a review now
/// brings its first card, asks Shall we begin?, whose Show Me a Card brings
/// that card at once, before any other (`WelcomePageState.firstCard`). It
/// shows in front of the other apps, floats over the app's other windows,
/// and only the page's end closes it, with no close button, so nobody skips
/// the question unawares. `make render` draws it for the real Ficha, and
/// Ficha Dev's debug menu shows it. The startup code doesn't wait for it:
/// what follows runs once the page ends, so App Intents and a second opening
/// reach the app meanwhile.
final class WelcomeWindow: NSWindow {
    /// Whether the page is open: until its end closes it, also while the app
    /// is hidden, which `isVisible` doesn't say.
    private(set) var isOpen = false

    /// The window for `app`'s page, closed, drawing `page`, which the engine
    /// opened, at the app's one size, which `model` keeps and the open page
    /// follows: 732 by 590 points on every step at 100%, grown with the size
    /// up to the largest that fits the visible frame of its screen
    /// (`SizedWindow.welcomePage`, ADR 0056), larger only when a step's text
    /// or buttons need more in the app's language (#639), with its animation
    /// moving as `animation` says, which only `make render`
    /// stills, and taking Ficha's decks once `readFichaDecks` read them, away
    /// from the main actor, nil when `make render` gave `page` them itself.
    /// The page listens to the stream `changes` makes, of the changes to the
    /// user's cards, from before it reads Ficha's decks, and offers the decks
    /// again at each (`WelcomePageState.cardsChanged()`, #641); `make
    /// render`'s stream ends at once. `answered` takes the page's opening as
    /// soon as the page answered whether Ficha opens at login
    /// (`AppOpening.isSetUp`), which can come a step before its end, Shall we
    /// begin?, for the app to keep the answer then. `ended` takes the page
    /// once it ended (`WelcomePageState.isOver`).
    init(
        app: AppVariant, model: AppModel, page: WelcomePageState, animation: WelcomeAnimation.Motion = .loops,
        changes: @escaping () -> AsyncStream<Void>,
        readFichaDecks: @escaping () async -> [FichaDeck: Result<FichaDeckFile, EngineError>]?,
        answered: @escaping (AppOpening) -> Void,
        ended: @escaping (WelcomePageState) -> Void
    ) {
        super.init(contentRect: .zero, styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: true)
        // The name Mission Control and VoiceOver read, which the page doesn't
        // show as a title.
        title = app.name
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        // The menu's Cards… can open while the page is open, and appearances
        // wait for the page: under that window, nobody would know. The review
        // panel floats too, so it, which comes only when asked for and closes
        // soon, still shows over the page, where the keyboard goes.
        level = .floating
        // A window that can't close or minimize shows these grayed instead.
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(button)?.isHidden = true
        }
        isReleasedWhenClosed = false
        isRestorable = false
        let content = NSHostingView(
            rootView: SizedWelcomePage(
                page: WelcomePage(
                    app: app, page: page, animation: animation, changes: changes, readFichaDecks: readFichaDecks,
                    answered: answered, ended: ended),
                model: model, screen: { [weak self] in self?.screen ?? NSScreen.main }))
        // The title bar shows nothing, so the page starts at the window's top.
        content.safeAreaRegions = []
        // The window takes the page's size, which the page fixes, the same on
        // every step but one whose content needs more, as the step changes,
        // and as the app's size changes while it's open.
        content.sizingOptions = [.minSize, .intrinsicContentSize, .maxSize]
        contentView = content
        setContentSize(content.fittingSize)
        NotificationCenter.default.addObserver(
            self, selector: #selector(keepWithinScreen), name: NSWindow.didResizeNotification, object: self)
    }

    /// Keeps the open window within the visible frame of its screen once it
    /// took another size, as the page grows with the app's size while it's
    /// open (ADR 0056), moving it no further than that takes, as the Cards
    /// window does.
    @objc private func keepWithinScreen() {
        guard isOpen, let visible = (screen ?? NSScreen.main)?.visibleFrame else { return }
        var origin = frame.origin
        origin.x = max(visible.minX, min(origin.x, visible.maxX - frame.width))
        origin.y = max(visible.minY, min(origin.y, visible.maxY - frame.height))
        if origin != frame.origin {
            setFrameOrigin(origin)
        }
    }

    /// Shows the window in the middle of the screen, in front of the other
    /// apps.
    func show() {
        isOpen = true
        center()
        bringForwardWithTheApp()
    }

    override func close() {
        super.close()
        isOpen = false
    }
}

/// What the Welcome page says, step by step, as the desktop mock draws it
/// (`mockups/desktop/index.html`, `WelcomePage`): first its animation
/// (`WelcomeAnimationView`), "Welcome to Ficha", what Ficha is and how it
/// works, naming FSRS, where to look for Ficha's icon, and Next (#638); then
/// what each answer does, "Your answer sets when a card comes back", a card
/// hopping along a line of time as each button lights, still with Reduce
/// Motion (`WelcomeAnswersView`), a sentence on the three buttons, and Back
/// and Next (#664); then "What do you want to remember?", that the decks come with Ficha, while it
/// offers one, and to pick a category or make one's own deck, with the
/// folders of Ficha's decks as tiles, two a row, each with its decks' emoji,
/// its name and how many decks and cards it brings, and Make my own deck as
/// the last tile, with its name field under them, and Skip and Next; a
/// folder's tile shows, in their place, its name, that the first deck is
/// picked here and the others wait in the Cards window, and its decks as
/// tiles, three a row, with Back, which Esc presses, and Next (#651), each
/// with its emoji, name, description, how many cards it brings and
/// Preview…, which shows the deck in the page, its cards beside the one
/// chosen, with Done, which Esc presses, and Pick This Deck, the default
/// button, each back to the folder's decks (#598, #640); under the tiles,
/// those of Ficha's decks whose cards became the user's while the page was
/// open, as iCloud brings them, which it no longer offers: "You already
/// have Flores de florería." (#641); then How fast? for the deck picked, with Back and Next, or
/// Continue, which ends the page, for the user's own deck when it doesn't
/// ask whether Ficha opens at login; then, when it does, that, with Open at
/// Login, the default button, and Not Now, which Esc presses; and, after one
/// of Ficha's decks whose first card a review now brings, Shall we begin?,
/// with Show Me a Card, the default button, and Later, which Esc presses.
/// Every step, the preview's too, is 732 by 590 points at least at 100%, and
/// that grown with the app's one size at any other, as every length of the
/// page is (ADR 0056), its content at the top and its buttons at the bottom
/// trailing corner, so the window keeps its size from step to step (#639). Its text wraps at the
/// animation's width, so a long language such as German makes a step taller
/// only when it needs more, and its buttons, which can't wrap, make it wider
/// when they need more. `WelcomePageState` decides all of it
/// (`WelcomePage.swift` in FichaData).
private struct WelcomePage: View {
    /// The space around each step at 100%, which grows with the app's size,
    /// as every length of the page does (`scaled(_:)`).
    private static let padding: CGFloat = 36
    /// The least each step takes inside the padding at 100%: as wide as the
    /// animation, which the text wraps at and the tiles of Ficha's decks
    /// share, and as tall as leaves the window 590 points tall, so it's
    /// 732 by 590 on every step at 100% (#639, provisional), and that grown
    /// with the app's size at any other (ADR 0056,
    /// `SizedWindow.welcomePage`), which `make render`'s Welcome windows
    /// check (`welcomeWindow` in `scripts/render`).
    private static let normalStepSize = CGSize(
        width: WelcomeAnimationView.size.width,
        height: CGFloat(SizedWindow.welcomePage.normal.height) - 2 * Self.padding)
    /// The width of the card chosen in the preview of one of Ficha's decks,
    /// at the page's trailing side, at 100% (#640, provisional).
    private static let previewCardWidth: CGFloat = 250
    /// The space between the preview's grid and its card, at 100%.
    private static let previewSpacing: CGFloat = 20
    /// The tallest a side's image shows in the preview's card, at 100%: less
    /// than the Cards window's detail's 320, so every card of Ficha's decks
    /// shows whole in the page's height, without scrolling (#640), the one
    /// that draws tallest too, by its picture and its formatted text, a
    /// painting on its 4:3 ground whose question and back take the most
    /// height under it (#644), as `make render`'s
    /// `welcome-preview-tallest` draws it. The tool works that card out from
    /// this height and `previewCardWidth` (`tallestCard(in:)` in
    /// `scripts/render`): change them there too.
    private static let previewImageHeight: CGFloat = 200

    let app: AppVariant
    @State private var page: WelcomePageState
    /// How the animation moves: in its loop, but for `make render`.
    let animation: WelcomeAnimation.Motion
    /// The user's cards' changes, from now on, as iCloud brings them from
    /// another device too, which the page offers Ficha's decks again at
    /// (#641).
    let changes: () -> AsyncStream<Void>
    let readFichaDecks: () async -> [FichaDeck: Result<FichaDeckFile, EngineError>]?
    let answered: (AppOpening) -> Void
    let ended: (WelcomePageState) -> Void
    @FocusState private var isNameFocused: Bool
    @Environment(\.colorScheme) private var colorScheme
    /// The app's one size, which the page grows with (ADR 0056), as its
    /// window's root sets it (`SizedWelcomePage`).
    @Environment(\.appSize) private var appSize

    /// `points`, a length of the page at 100%, at the app's size.
    private func scaled(_ points: CGFloat) -> CGFloat {
        CGFloat(appSize.scaled(points))
    }

    /// The least each step takes inside the padding, at the app's size.
    private var stepSize: CGSize {
        CGSize(width: scaled(Self.normalStepSize.width), height: scaled(Self.normalStepSize.height))
    }

    /// The width of the preview's grid, at the page's leading side, which its
    /// card leaves it: 390 points at 100%, which hold three tiles a row, so
    /// four rows, a dozen tiles, show in the page's height; four a row would
    /// take 478 (`CardSize.tileWidth`), leaving the card too narrow. The
    /// grid's tiles grow with the app's size as the page does, so it holds
    /// three a row at every size.
    private var previewGridWidth: CGFloat {
        stepSize.width - scaled(Self.previewCardWidth) - scaled(Self.previewSpacing)
    }

    init(
        app: AppVariant, page: WelcomePageState, animation: WelcomeAnimation.Motion,
        changes: @escaping () -> AsyncStream<Void>,
        readFichaDecks: @escaping () async -> [FichaDeck: Result<FichaDeckFile, EngineError>]?,
        answered: @escaping (AppOpening) -> Void,
        ended: @escaping (WelcomePageState) -> Void
    ) {
        self.app = app
        _page = State(initialValue: page)
        self.animation = animation
        self.changes = changes
        self.readFichaDecks = readFichaDecks
        self.answered = answered
        self.ended = ended
    }

    var body: some View {
        // Each step's content keeps its ideal height, at the top, and its
        // buttons, last, take in their frame the height the content leaves,
        // so they sit at the step's foot, with the stack's spacing over them
        // once, where a `Spacer` before them would add it twice. The decks
        // step and the preview do the opposite: their tiles take the height
        // their head and buttons leave, and scroll.
        SizeAtLeast(least: stepSize) {
            VStack(alignment: .leading, spacing: scaled(20)) {
                switch page.step {
                case .intro: intro
                case .answers: answersStep
                case .start:
                    if let preview = page.preview {
                        previewOfADeck(preview)
                    } else {
                        start
                    }
                case .howFast: howFast
                case .openAtLogin: openAtLogin
                case .shallWeBegin: shallWeBegin
                }
            }
        }
        .padding(scaled(Self.padding))
        .fixedSize()
        .task {
            // Listening before reading, so no change falls in between, as the
            // Cards window does.
            let cardsChanging = changes()
            // Away from the main actor, since reading them takes a while:
            // nil when `make render` gave the page its own.
            if let read = await readFichaDecks() {
                page.offerFichaDecks(read)
            }
            // A deck whose cards became the user's, as iCloud brings them,
            // leaves the decks the page offers on its animation, what each
            // answer does and its decks, and, from How fast?, once Back
            // returns there (#641, #664).
            for await _ in cardsChanging {
                page.cardsChanged()
            }
        }
        .failureAlert(failure)
    }

    // MARK: The animation

    /// The animation, with what it says under it (#638): welcome, what Ficha
    /// is and how it works, naming FSRS, and, smaller, where to look for
    /// Ficha's icon; and Next.
    @ViewBuilder private var intro: some View {
        WelcomeAnimationView(app: app, motion: animation)
        // Spaced closer than the other steps' text, so that, under the
        // animation, it fits in the page's least height with its button.
        VStack(alignment: .leading, spacing: scaled(8)) {
            Text(
                "Welcome to \(app.name)",
                comment: "The title of the Welcome page's first step, under its animation. The name is the app's."
            )
            .scaledFont(.title, weight: .semibold)
            Text(
                """
                \(app.name) helps you learn anything, a little at a time. Every so often, a small card drops from \
                the menu bar. You answer in seconds and get back to work.
                """,
                comment: """
                    On the Welcome page's first step, under Welcome to the app: what the app is and what it does. The \
                    name is the app's.
                    """
            )
            .scaledFont(.title3)
            Text(
                """
                Behind it, FSRS, a spaced-repetition algorithm, optimizes your retention: it brings each card back \
                just before you'd forget it.
                """,
                comment: """
                    On the Welcome page's first step, after what the app is: how it works. FSRS is the name of the \
                    scheduler the app uses, Free Spaced Repetition Scheduler, which stays as it is.
                    """
            )
            .scaledFont(.title3)
            Text(
                """
                Look for \(Text(Image(menuBarSymbol: app.menuBarSymbol))) at the top of your screen. Can't see it? \
                Open \(app.name) again to reach your cards.
                """,
                comment: """
                    On the Welcome page's first step, smaller, after how the app works. The first value is the app's \
                    icon in the menu bar, drawn in the text. The second is the app's name.
                    """
            )
            .scaledFont(.body)
            .foregroundStyle(.secondary)
            .accessibilityLabel(
                Text(
                    """
                    Look for the \(app.name) icon at the top of your screen. Can't see it? Open \(app.name) again \
                    to reach your cards.
                    """,
                    comment: """
                        What VoiceOver reads on the Welcome page for the sentence that draws the app's icon in the \
                        menu bar, which it names instead. The two values are the app's name.
                        """))
        }
        .frame(width: stepSize.width, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        nextButton
            .controlSize(.large)
            .frame(minWidth: stepSize.width, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    // MARK: What each answer does

    /// What each answer does (ADR 0056, #664): its title, the drawing of a
    /// card hopping along the spans the scheduler gives
    /// (`WelcomeAnswersView`), what each answer does in a sentence, Kind of
    /// too, and Back, which Esc presses, back to the animation, and Next.
    @ViewBuilder private var answersStep: some View {
        Text(
            "Your answer sets when a card comes back",
            comment: "The title of the Welcome page's step on what each of the review panel's answers does."
        )
        .scaledFont(.title, weight: .semibold)
        .frame(width: stepSize.width, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        if let answers = page.answers {
            WelcomeAnswersView(answers: answers, motion: animation)
        }
        Text(
            "Got it sends a card further each time. Forgot brings it back soon. Kind of, a bit sooner than Got it.",
            comment: """
                On the Welcome page's step on what each answer does, under its drawing: what the review panel's \
                three buttons do.
                """
        )
        .scaledFont(.title3)
        .frame(width: stepSize.width, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        HStack {
            Button {
                page.goBack()
            } label: {
                // A key of its own, apart from How fast?'s Back and a
                // folder's, since each goes back to another step.
                Text(
                    String(
                        localized: "welcome.answers.back", defaultValue: "Back",
                        comment: "A button of the Welcome page's step on what each answer does: to the first step."))
            }
            .keyboardShortcut(.cancelAction)
            nextButton
        }
        .controlSize(.large)
        .frame(minWidth: stepSize.width, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    // MARK: The decks

    /// The decks step, in two levels, at the page's size (#651): first
    /// "What do you want to remember?", with, under it, that Ficha's decks
    /// come with it, while the page offers one (#638), and that the user
    /// picks a category or makes their own deck; the folders of Ficha's
    /// decks as tiles, two a row, and Make my own deck as the last tile,
    /// with its name field under them once it's picked; and Skip and Next.
    /// Then, once a folder is chosen, the folder's name, that the first deck
    /// is picked here and the others wait in the Cards window, its decks as
    /// tiles, three a row, and Back and Next. The tiles scroll down, never
    /// sideways, when they need more than the page's height, which the step
    /// keeps (#639). Under them, those of Ficha's decks whose cards became
    /// the user's while the page was open, by name (#641), with a folder
    /// open those of that folder.
    @ViewBuilder private var start: some View {
        VStack(alignment: .leading, spacing: scaled(15)) {
            Group {
                if let folder = page.folder {
                    folderHead(folder)
                } else {
                    foldersHead
                }
            }
            .frame(width: stepSize.width, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            ScrollView {
                Group {
                    if let folder = page.folder {
                        tiles(folder.decks, perRow: 3) { file in
                            tile(file)
                        }
                    } else {
                        tiles(page.folders.map(Optional.some) + [nil], perRow: 2) { folder in
                            if let folder {
                                folderTile(folder)
                            } else {
                                ownDeckTile
                            }
                        }
                    }
                }
                // Room for a focused tile's ring, which the scroll view's
                // edges would cut, and which the scroll view takes back from
                // the page's margin, so the tiles line up with the title.
                .padding(scaled(4))
                .accessibilityElement(children: .contain)
                .accessibilityLabel(
                    Text(
                        "Ficha's decks",
                        comment: """
                            The name of the Welcome page's group of the folders of Ficha's decks, or of one folder's \
                            decks, which VoiceOver reads.
                            """))
            }
            // As wide as the step, with the tiles' room for their rings, and
            // wider only when the step's buttons make it so, the tiles kept
            // at its leading edge; and taking the height the page leaves
            // them, asking for none, so the page's least size, not how many
            // tiles there are, sets the page's: 732 by 590 at 100%.
            .frame(
                minWidth: stepSize.width + scaled(8), idealWidth: stepSize.width + scaled(8), maxWidth: .infinity,
                minHeight: 0, idealHeight: 0, maxHeight: .infinity, alignment: .top
            )
            .padding(.horizontal, scaled(-4))
            Group {
                if page.folder == nil {
                    ownDeckName
                }
                if !page.namedAlreadyYours.isEmpty {
                    // Their names are verbatim, in Spanish for now (ADR 0040).
                    Text(
                        "You already have \(page.namedAlreadyYours.map(\.shownName).formatted(.list(type: .and))).",
                        comment: """
                            On the Welcome page, under the decks that come with the app, to pick from: those whose \
                            cards became the user's while the page was open, as iCloud brought them from another \
                            device, which it no longer offers. The value is their names, as a list.
                            """
                    )
                    .scaledFont(.body)
                    .foregroundStyle(.secondary)
                }
            }
            .frame(width: stepSize.width, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(minWidth: stepSize.width, maxHeight: .infinity, alignment: .topLeading)
        HStack {
            if page.folder == nil {
                Button {
                    act { $0.skip() }
                } label: {
                    Text(
                        "Skip",
                        comment: """
                            A button of the Welcome page's step with Ficha's decks, beside Next: passes the page \
                            without adding or making a deck.
                            """)
                }
            } else {
                Button {
                    page.goBack()
                } label: {
                    // A key of its own, apart from How fast?'s Back, whose
                    // comment says where that one goes.
                    Text(
                        String(
                            localized: "welcome.folder.back", defaultValue: "Back",
                            comment: """
                                A button of the Welcome page's decks of one folder of Ficha's decks: back to the \
                                folders, with nothing picked.
                                """))
                }
                .keyboardShortcut(.cancelAction)
            }
            nextButton
                .disabled(!page.canGoOn)
        }
        .controlSize(.large)
        .frame(minWidth: stepSize.width, alignment: .trailing)
    }

    /// The folders' head: "What do you want to remember?", and, under it,
    /// that Ficha's decks come with it, while the page offers one (#638),
    /// and that the user picks a category or makes their own deck.
    @ViewBuilder private var foldersHead: some View {
        VStack(alignment: .leading, spacing: scaled(15)) {
            Text(
                "What do you want to remember?",
                comment: "On the Welcome page, over the folders of Ficha's decks to pick from, and Make my own deck."
            )
            .scaledFont(.title2, weight: .semibold)
            Group {
                if page.saysDecksComeWithFicha {
                    Text(
                        "These decks come with \(app.name), ready to start. Pick a category, or make your own deck.",
                        comment: """
                            On the Welcome page, under What do you want to remember? and over the folders of the \
                            decks that come with the app, which it calls categories, while it offers one of those \
                            decks. The name is the app's.
                            """)
                } else {
                    Text(
                        "Pick a category, or make your own deck.",
                        comment: """
                            On the Welcome page, under What do you want to remember?, when it offers none of the \
                            decks that come with the app: over the tile that makes the user's own deck.
                            """)
                }
            }
            .scaledFont(.title3)
        }
    }

    /// A folder's head, once it's chosen: its name, and that the user picks
    /// their first deck here, the others waiting in the Cards window.
    private func folderHead(_ folder: WelcomePageState.Folder) -> some View {
        VStack(alignment: .leading, spacing: scaled(15)) {
            // Verbatim, in Spanish for now (ADR 0040).
            Text(verbatim: folder.name)
                .scaledFont(.title2, weight: .semibold)
            Text(
                "Pick your first deck. The others wait in the Cards window, for whenever you want them.",
                comment: """
                    On the Welcome page, under the name of a folder of the decks that come with the app, over its \
                    decks, to pick one from.
                    """
            )
            .scaledFont(.title3)
        }
    }

    /// `items` as tiles, `perRow` a row, a row after another, down, each as
    /// wide as the others, so `perRow` fill the step's width, and as tall
    /// as its row's tallest, which each fills.
    private func tiles<Item, Tile: View>(
        _ items: [Item], perRow: Int, @ViewBuilder tile: @escaping (Item) -> Tile
    ) -> some View {
        let spacing = scaled(12)
        let width = (stepSize.width - spacing * CGFloat(perRow - 1)) / CGFloat(perRow)
        let rows = stride(from: 0, to: items.count, by: perRow).map { start in
            Array(start..<min(start + perRow, items.count))
        }
        // At the step's leading edge, under its title, also when a row is
        // short, as a folder of two decks or Make my own deck alone.
        return VStack(alignment: .leading, spacing: spacing) {
            ForEach(rows, id: \.self) { row in
                HStack(alignment: .top, spacing: spacing) {
                    ForEach(row, id: \.self) { index in
                        tile(items[index])
                            .frame(width: width)
                            .frame(maxHeight: .infinity)
                    }
                }
                // As tall as the row's tallest tile, which each fills.
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(width: stepSize.width, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// One folder of Ficha's decks as a tile, which a click opens (#651):
    /// the emoji of each of its decks the page offers, its name, and how
    /// many of those decks and their cards it brings, "3 decks · 90 cards".
    private func folderTile(_ folder: WelcomePageState.Folder) -> some View {
        Button {
            page.chooseFolder(folder.name)
        } label: {
            VStack(alignment: .leading, spacing: scaled(3)) {
                Text(verbatim: folder.emojis.joined(separator: " "))
                    .scaledFont(size: 32)
                    .accessibilityHidden(true)
                // Verbatim, in Spanish for now (ADR 0040).
                Text(verbatim: folder.name)
                    .scaledFont(.title3, weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                Text(
                    "\(folder.decks.count) decks · \(folder.cardCount) cards",
                    comment: """
                        On the Welcome page, on the tile of a folder of the decks that come with the app: how many \
                        of its decks it offers, and how many cards they bring.
                        """
                )
                .scaledFont(.callout)
                .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, scaled(18))
            .padding(.vertical, scaled(15))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: scaled(12)).fill(.fill.quaternary))
            .contentShape(.rect(cornerRadius: scaled(12)))
        }
        .buttonStyle(.plain)
    }

    /// Make my own deck, the folders' last tile, which a click picks, or
    /// leaves when it's picked, filled and outlined in the accent while
    /// it's picked, as a deck's tile is; its name field shows under the
    /// tiles (`ownDeckName`).
    private var ownDeckTile: some View {
        let isPicked = page.pick == .ownDeck
        return Button {
            page.chooseOwnDeck(!isPicked)
        } label: {
            VStack(alignment: .leading, spacing: scaled(3)) {
                Image(systemName: "plus")
                    .scaledFont(size: 28, weight: .medium)
                    .foregroundStyle(.tint)
                    .frame(height: scaled(38))
                    .accessibilityHidden(true)
                Text(
                    "Make my own deck",
                    comment: "On the Welcome page, after Ficha's decks: the user makes a deck of their own instead."
                )
                .scaledFont(.title3, weight: .semibold)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, scaled(18))
            .padding(.vertical, scaled(15))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { pickedBackground(isPicked) }
            .contentShape(.rect(cornerRadius: scaled(12)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? [.isSelected] : [])
    }

    /// A tile's background: filled and outlined in the accent while it's
    /// picked, as How fast?'s chosen pace is, or a quiet fill.
    @ViewBuilder private func pickedBackground(_ isPicked: Bool) -> some View {
        if isPicked {
            RoundedRectangle(cornerRadius: scaled(12))
                .fill(.tint.opacity(colorScheme == .dark ? 0.3 : 0.16))
                .overlay {
                    RoundedRectangle(cornerRadius: scaled(12))
                        .strokeBorder(.tint, lineWidth: 1)
                }
        } else {
            RoundedRectangle(cornerRadius: scaled(12))
                .fill(.fill.quaternary)
        }
    }

    /// One of Ficha's decks as a tile, which a click picks, filling the width
    /// and the height the row gives it: its emoji, its name, its
    /// description, as it reads, how many cards it brings, and Preview…, a
    /// button of its own over the tile's foot, which the tile leaves room
    /// for; the picked one filled and outlined in the accent, as How fast?'s
    /// chosen pace is.
    private func tile(_ file: FichaDeckFile) -> some View {
        let isPicked = page.pick == .fichaDeck(file.deck)
        return Button {
            page.pickFichaDeck(file.deck)
        } label: {
            VStack(alignment: .leading, spacing: scaled(3)) {
                if let emoji = file.emoji {
                    Text(verbatim: emoji)
                        .scaledFont(size: 32)
                }
                Text(verbatim: file.deck.shownName)
                    .scaledFont(.title3, weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                if let description = file.description {
                    TextAsItReads(description)
                        .scaledFont(.body)
                        .foregroundStyle(.secondary)
                }
                cardCount(file.cardCount)
                    .scaledFont(.callout)
                    .foregroundStyle(.tertiary)
                // Room for Preview…, which sits over it, outside the
                // button that picks.
                previewLabel
                    .padding(.top, scaled(6))
                    .hidden()
            }
            .padding(.horizontal, scaled(18))
            .padding(.vertical, scaled(15))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background { pickedBackground(isPicked) }
            .contentShape(.rect(cornerRadius: scaled(12)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? [.isSelected] : [])
        .overlay(alignment: .bottomLeading) {
            Button {
                page.previewFichaDeck(file.deck)
            } label: {
                previewLabel
            }
            .buttonStyle(.link)
            .accessibilityLabel(
                Text(
                    "Preview \(file.deck.shownName)",
                    comment: """
                        What VoiceOver reads for the Preview… button on a tile of one of Ficha's decks on the \
                        Welcome page, with the deck's name.
                        """)
            )
            .padding(.horizontal, scaled(18))
            .padding(.vertical, scaled(15))
        }
    }

    /// Preview…'s title, under a tile's count of cards.
    private var previewLabel: some View {
        Text(
            "Preview…",
            comment: """
                A button on a tile of one of Ficha's decks on the Welcome page: shows all the deck's cards in the \
                page, without picking or adding it.
                """
        )
        .scaledFont(.callout)
    }

    /// How many cards one of Ficha's decks brings, "30 cards", as its tile
    /// and its preview say it.
    private func cardCount(_ count: Int) -> Text {
        Text(
            "\(count) cards",
            comment: """
                On the Welcome page, on a tile of one of Ficha's decks and at the top of its preview: how many cards \
                it brings.
                """)
    }

    /// The field for the name of the user's own deck, once Make my own deck
    /// is picked, which takes the focus, with why the name is refused, under
    /// it, as the New Deck sheet says it; large, as the page's buttons are.
    @ViewBuilder private var ownDeckName: some View {
        if page.asksForOwnDeckName {
            VStack(alignment: .leading, spacing: scaled(9)) {
                TextField(
                    String(
                        localized: "Deck name",
                        comment: "The Welcome page's field for the name of the user's own deck."),
                    text: Binding(get: { page.ownDeckName }, set: { page.nameOwnDeck($0) })
                )
                .textFieldStyle(.roundedBorder)
                .focused($isNameFocused)
                // A focused text field keeps Return from reaching the default
                // button.
                .onSubmit {
                    page.goOn()
                }
                .task {
                    isNameFocused = true
                }
                if case .refused(let error)? = page.ownDeckEntry {
                    Text(error.localizedDescription)
                        .scaledFont(.body)
                        .foregroundStyle(.red)
                }
            }
            .controlSize(.large)
        }
    }
    // MARK: The preview

    /// One of Ficha's decks seen whole, in the page in place of its folder's
    /// decks, at the page's size (#640, #651): its emoji and name at the top, with
    /// how many cards it brings under them; then its cards as tiles at the
    /// leading side, which scroll, three a row at 100%, so a dozen show in
    /// the page's height, and the card chosen, whole, at the trailing side;
    /// and Done, on Esc, which closes it with the pick as it was, and Pick
    /// This Deck, on Return, which picks the deck, each back to the folder's
    /// decks.
    /// The grid takes the keyboard as the preview opens, so the arrow keys
    /// move the choice at once, and a click or Tab gives it back.
    @ViewBuilder private func previewOfADeck(_ preview: FichaDeckPreview) -> some View {
        VStack(alignment: .leading, spacing: scaled(15)) {
            VStack(alignment: .leading, spacing: scaled(2)) {
                Text(verbatim: preview.title)
                    .scaledFont(.title2, weight: .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                cardCount(preview.cardCount)
                    .scaledFont(.title3)
                    .foregroundStyle(.secondary)
            }
            .frame(width: stepSize.width, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: scaled(Self.previewSpacing)) {
                ScrollView {
                    FichaDeckGrid(preview: preview, takesFocus: true) { index in
                        page.choosePreviewCard(index)
                    } move: { move, tilesPerRow in
                        page.movePreviewChoice(move, tilesPerRow: tilesPerRow)
                    }
                    // Room for the chosen tile's ring and shadow, which the
                    // scroll view's edges would cut.
                    .padding(scaled(4))
                }
                .frame(idealWidth: previewGridWidth, maxWidth: .infinity)
                Group {
                    if let card = preview.chosenCard {
                        FichaDeckCardView(card: card, margin: 0, imageHeight: Self.previewImageHeight) { name in
                            preview.image(name)
                        }
                    }
                }
                .frame(width: scaled(Self.previewCardWidth))
            }
            // The grid and the card take the height the page leaves them,
            // and ask for none, so the page's least size, not the deck's
            // length, sets the page's: 732 by 590 at 100%.
            .frame(minHeight: 0, idealHeight: 0, maxHeight: .infinity, alignment: .top)
        }
        .frame(minWidth: stepSize.width, maxHeight: .infinity, alignment: .topLeading)
        HStack {
            Button {
                page.closePreview()
            } label: {
                // A key of its own, since "Done" names other buttons, which a
                // language may word apart from this one.
                Text(
                    String(
                        localized: "preview.done", defaultValue: "Done",
                        comment: """
                            A button of the Welcome page's preview of one of Ficha's decks, on Esc: back to the \
                            decks to pick from, with the pick as it was.
                            """))
            }
            .keyboardShortcut(.cancelAction)
            Button {
                page.pickPreviewedDeck()
            } label: {
                Text(
                    "Pick This Deck",
                    comment: """
                        The default button of the Welcome page's preview of one of Ficha's decks: picks the deck it \
                        shows, back to the decks to pick from.
                        """)
            }
            .keyboardShortcut(.defaultAction)
        }
        .controlSize(.large)
        .frame(minWidth: stepSize.width, alignment: .trailing)
    }

    // MARK: How fast?

    /// How fast? for the deck picked, its text a step larger than in the
    /// Cards window's sheet, as the page's is (#639), with the hint under
    /// it, and Back and Next.
    @ViewBuilder private var howFast: some View {
        if let howFast = page.howFast {
            HowFastQuestion(howFast: howFast, isLarge: true) { pace in
                page.chooseHowFastPace(pace)
            } putFirst: { isFirst in
                page.putHowFastFirst(isFirst)
            }
            .frame(width: stepSize.width, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        Text(
            "You can change it later in Settings, under Pace.",
            comment: "On the Welcome page, under How fast?'s paces."
        )
        .scaledFont(.body)
        .foregroundStyle(.secondary)
        .frame(width: stepSize.width, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        HStack {
            Button {
                page.goBack()
            } label: {
                // A key of its own, since a card's side is "Back" too, which a
                // language may word apart from a button that goes back, as
                // Spanish's "Reverso" and "Atrás".
                Text(
                    String(
                        localized: "welcome.back", defaultValue: "Back",
                        comment: "A button of the Welcome page's How fast?: back to the decks to pick from."))
            }
            .keyboardShortcut(.cancelAction)
            nextButton
        }
        .controlSize(.large)
        .frame(minWidth: stepSize.width, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    /// Next, the default button of the first three steps and of How fast?; on
    /// How fast?, Continue when it ends the page, for a deck of the user's own
    /// when the page doesn't ask whether the app opens at login, since no step
    /// follows then (`WelcomePageState.howFastEndsThePage`).
    private var nextButton: some View {
        Button {
            act { $0.goOn() }
        } label: {
            if page.howFastEndsThePage {
                Text(
                    "Continue",
                    comment: """
                        The Welcome page's button that gets the deck ready when the app already opens at login: on \
                        How fast?, for a deck of the user's own, which ends the page, or after How fast?, to try \
                        again once getting the deck ready failed.
                        """)
            } else {
                Text("Next", comment: "A button of the Welcome page: on to its next step.")
            }
        }
        .keyboardShortcut(.defaultAction)
    }

    // MARK: Whether Ficha opens at login

    /// Whether Ficha opens at login, when the page asks it, and its buttons.
    /// When it doesn't ask, How fast?'s Next or Continue does this step's
    /// work, so this step shows only Continue once getting the deck ready
    /// failed, to try again.
    @ViewBuilder private var openAtLogin: some View {
        if page.opening.asks {
            VStack(alignment: .leading, spacing: scaled(12)) {
                Text(
                    "Open \(app.name) when you log in?",
                    comment: "The question on the Welcome page. The name is the app's."
                )
                .scaledFont(.title2, weight: .semibold)
                Text(
                    "\(app.name) shows you cards only while it's open. You can change this later in Settings.",
                    comment: "On the Welcome page, under whether the app opens at login. The name is the app's."
                )
                .scaledFont(.title3)
            }
            .frame(width: stepSize.width, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        loginButtons
    }

    /// The buttons of whether Ficha opens at login, at the page's bottom
    /// trailing corner, the default one last, as an alert has them, each as
    /// wide as its title, however wide that makes the page: each gets the
    /// deck ready and answers, then ends the page, or goes on to Shall we
    /// begin? after one of Ficha's decks whose first card a review now
    /// brings.
    private var loginButtons: some View {
        HStack {
            if page.opening.asks {
                Button {
                    act { $0.answer(.notNow) }
                } label: {
                    Text("Not Now", comment: "A button of the Welcome page: the app doesn't open at login.")
                }
                .keyboardShortcut(.cancelAction)
                Button {
                    act { $0.answer(.openAtLogin) }
                } label: {
                    Text("Open at Login", comment: "A button of the Welcome page: the app opens at login.")
                }
                .keyboardShortcut(.defaultAction)
            } else {
                Button {
                    act { $0.answer(.continued) }
                } label: {
                    Text(
                        "Continue",
                        comment: """
                            The Welcome page's button that gets the deck ready when the app already opens at login: \
                            on How fast?, for a deck of the user's own, which ends the page, or after How fast?, to \
                            try again once getting the deck ready failed.
                            """)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .controlSize(.large)
        .frame(minWidth: stepSize.width, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    /// Does `action` on the page, as one of its buttons does, then hands
    /// over the page's opening as soon as that answered whether Ficha opens
    /// at login, for the app to keep the answer and turn start at login on
    /// at once, also when Shall we begin? still follows, and the page once
    /// that ended it.
    private func act(_ action: (inout WelcomePageState) -> Void) {
        let wasAnswered = page.opening.isSetUp
        action(&page)
        if !wasAnswered, page.opening.isSetUp {
            answered(page.opening)
        }
        if page.isOver {
            ended(page)
        }
    }

    // MARK: Shall we begin?

    /// Shall we begin?, once one of Ficha's decks was added and a review now
    /// brings its first card: that the card is ready, and Later and Show Me
    /// a Card, at the page's bottom trailing corner, as the login step's
    /// buttons are, each ending the page.
    @ViewBuilder private var shallWeBegin: some View {
        VStack(alignment: .leading, spacing: scaled(12)) {
            Text(
                "Shall we begin?",
                comment: "The question of the Welcome page's last step, once one of Ficha's decks was added."
            )
            .scaledFont(.title2, weight: .semibold)
            if let deck = page.addedFichaDeck {
                Text(
                    "Your first card from \(deck.shownName) is ready.",
                    comment: """
                        On the Welcome page's last step, under Shall we begin?. The name is the deck's, one of \
                        Ficha's decks, which the page just added.
                        """
                )
                .scaledFont(.title3)
            }
        }
        .frame(width: stepSize.width, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        HStack {
            Button {
                act { $0.later() }
            } label: {
                Text(
                    "Later",
                    comment: """
                        A button of the Welcome page's last step, Shall we begin?: closes the page, and the deck's \
                        first card comes on its own.
                        """)
            }
            .keyboardShortcut(.cancelAction)
            Button {
                act { $0.showMeACard() }
            } label: {
                Text(
                    "Show Me a Card",
                    comment: """
                        The default button of the Welcome page's last step, Shall we begin?: closes the page and \
                        opens the review panel on the first card of the deck the page added.
                        """)
            }
            .keyboardShortcut(.defaultAction)
        }
        .controlSize(.large)
        .frame(minWidth: stepSize.width, maxHeight: .infinity, alignment: .bottomTrailing)
    }

    /// What the page says went wrong, as an alert, which closing it clears.
    private var failure: Binding<Failure?> {
        Binding {
            page.failure.map { error in
                Failure(
                    title: LocalizedStringResource(
                        "Couldn't get your deck ready", comment: "An alert's title on the Welcome page."),
                    error: error)
            }
        } set: {
            if $0 == nil {
                page.dismissFailure()
            }
        }
    }
}

/// The Welcome page at the app's one size (ADR 0056), which `model` keeps
/// and the open page follows at once, up to the largest that fits its
/// screen (`SizedWindow.largestSize(upTo:on:)`): the page grown with it, in a
/// window as large as the page, so the window is `SizedWindow.welcomePage`'s
/// size at that size on a step that needs no more. Only on a screen too
/// small for the page at 80% does it scroll, past the screen's visible
/// frame. The page is made once, as the window is, so a change of size
/// doesn't open its state again.
private struct SizedWelcomePage: View {
    let page: WelcomePage
    let model: AppModel
    /// The window's screen, or the one in front before it shows.
    let screen: () -> NSScreen?

    var body: some View {
        let screen = screen()
        let visible = screen?.visibleFrame.size
        // The scroll view's ideal size is the page's, which the frame caps at
        // the screen's, and the hosting view gives the window.
        ScrollView([.horizontal, .vertical]) {
            page
        }
        .frame(maxWidth: visible?.width ?? .infinity, maxHeight: visible?.height ?? .infinity)
        .fixedSize()
        .sizedAsTheApp(SizedWindow.welcomePage.largestSize(upTo: model.size, on: screen))
    }
}

/// A Welcome page's step at its ideal size, or at `least` in a dimension
/// where that's more, laid out in the size it takes, so the page keeps one
/// size from step to step and grows only for a step that needs more (#639).
/// The page's `.fixedSize()`, which its window needs to take the page's size,
/// asks the step for its ideal size, at which a stack ends right under its
/// content; a frame with an ideal size would take that size even when the
/// step needs more. Offered the size it takes, the step's stack puts its
/// buttons at its foot. SwiftUI's `Layout` is standard; this one is ours.
private struct SizeAtLeast: Layout {
    let least: CGSize

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let step = subviews.first else {
            return least
        }
        let ideal = step.sizeThatFits(.unspecified)
        return CGSize(width: max(least.width, ideal.width), height: max(least.height, ideal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
