import AppKit
import FichaCore
import FichaData
import SwiftUI

/// The Welcome page, in a window of its own, the first time the real Ficha
/// opens on a Mac (ADR 0035, #467): it says Ficha lives in the menu bar, shows
/// its icon, and offers Ficha's decks or a deck of one's own, or Skip; then
/// How fast? for it; then asks whether Ficha opens at login, as `AppOpening`
/// says. It shows in front of the other apps, floats over the app's other
/// windows, and only its last button closes it, or Skip when it doesn't ask,
/// with no close button, so nobody skips the question unawares. `make render`
/// draws it for the real Ficha, and Ficha Dev's debug menu shows it. The
/// startup code doesn't wait for it: what follows runs once the page ends, so
/// App Intents and a second opening reach the app meanwhile.
final class WelcomeWindow: NSWindow {
    /// Whether the page is open: until its last button closes it, or Skip
    /// when it doesn't ask, also while the app is hidden, which `isVisible`
    /// doesn't say.
    private(set) var isOpen = false

    /// The window for `app`'s page, closed, drawing `page`, which the engine
    /// opened, as large as each step's text, tiles and buttons need in the
    /// app's language, and taking Ficha's decks once `readFichaDecks` read
    /// them, away from the main actor, nil when `make render` gave `page`
    /// them itself. `ended` takes the page once its last button ended it, or
    /// Skip when it doesn't ask.
    init(
        app: AppVariant, page: WelcomePageState,
        readFichaDecks: @escaping () async -> [FichaDeck: Result<FichaDeckFile, EngineError>]?,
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
            rootView: WelcomePage(app: app, page: page, readFichaDecks: readFichaDecks, ended: ended))
        // The title bar shows nothing, so the page starts at the window's top.
        content.safeAreaRegions = []
        // The window takes each step's size, which the page fixes, as the
        // step changes.
        content.sizingOptions = [.minSize, .intrinsicContentSize, .maxSize]
        contentView = content
        setContentSize(content.fittingSize)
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
/// (`mockups/desktop/index.html`, `WelcomePage`): first that Ficha lives in
/// the menu bar, and "What do you want to remember?", with Ficha's decks as
/// tiles, each with its emoji, name, description, how many cards it brings
/// and Preview…, which opens a sheet with all its cards and Done (#598),
/// and Make my own deck, with its name field, and Skip and Next;
/// then How fast? for the deck picked, with Back and Next, or Continue, which
/// ends the page, when it doesn't ask whether Ficha opens at login; then, when
/// it does, that, with Open at Login, the default button, and Not Now, which
/// Esc presses. Its text wraps at a fixed width, so a long language such as
/// German makes it taller, and its buttons, which can't wrap, make it wider
/// when they need more.
/// `WelcomePageState` decides all of it (`WelcomePage.swift` in FichaData).
private struct WelcomePage: View {
    /// The width the text wraps at, which the three tiles share.
    private static let textWidth: CGFloat = 440

    let app: AppVariant
    @State private var page: WelcomePageState
    let readFichaDecks: () async -> [FichaDeck: Result<FichaDeckFile, EngineError>]?
    let ended: (WelcomePageState) -> Void
    @FocusState private var isNameFocused: Bool
    @Environment(\.colorScheme) private var colorScheme

    init(
        app: AppVariant, page: WelcomePageState,
        readFichaDecks: @escaping () async -> [FichaDeck: Result<FichaDeckFile, EngineError>]?,
        ended: @escaping (WelcomePageState) -> Void
    ) {
        self.app = app
        _page = State(initialValue: page)
        self.readFichaDecks = readFichaDecks
        self.ended = ended
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            switch page.step {
            case .start: start
            case .howFast: howFast
            case .openAtLogin: openAtLogin
            // The tests first's stubs: the page never shows these steps yet,
            // and the code round draws them (#597).
            case .intro, .shallWeBegin: EmptyView()
            }
        }
        .padding(24)
        .fixedSize()
        .sheet(isPresented: isPreviewing) {
            if let preview = page.preview {
                previewSheet(preview)
            }
        }
        .task {
            // Away from the main actor, since reading them takes a while:
            // nil when `make render` gave the page its own.
            if let read = await readFichaDecks() {
                page.offerFichaDecks(read)
            }
        }
        .failureAlert(failure)
    }

    // MARK: The first step

    /// That Ficha lives in the menu bar, Ficha's decks and Make my own deck,
    /// and Skip and Next.
    @ViewBuilder private var start: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(
                "\(app.name) lives in the menu bar",
                comment: "The title of the Welcome page, the first time the app opens on a Mac. The name is the app's."
            )
            .font(.title2.bold())
            Text(
                """
                Look for \(Text(Image(menuBarSymbol: app.menuBarSymbol))) at the top of your screen. From there, \
                \(app.name) shows you a card every so often. If you can't see the icon, open \(app.name) again to \
                reach your cards.
                """,
                comment: """
                    On the Welcome page, under that the app lives in the menu bar. The first value is the app's \
                    icon in the menu bar, drawn in the text. The other two are the app's name.
                    """
            )
            .accessibilityLabel(
                Text(
                    """
                    Look for the \(app.name) icon at the top of your screen. From there, \(app.name) shows you a \
                    card every so often. If you can't see the icon, open \(app.name) again to reach your cards.
                    """,
                    comment: """
                        What VoiceOver reads on the Welcome page for the sentence that draws the app's icon in the \
                        menu bar, which it names instead. The three values are the app's name.
                        """))
        }
        .frame(width: Self.textWidth, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        Divider()
            .frame(width: Self.textWidth)
        VStack(alignment: .leading, spacing: 10) {
            Text(
                "What do you want to remember?",
                comment: "On the Welcome page, over Ficha's decks to pick from, and Make my own deck."
            )
            .font(.headline)
            HStack(alignment: .top, spacing: 8) {
                ForEach(page.fichaDecks, id: \.deck) { file in
                    tile(file)
                }
            }
            // As tall as the tallest tile, which each fills.
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(
                Text("Ficha's decks", comment: "The name of the Welcome page's group of decks, which VoiceOver reads."))
            ownDeck
        }
        .frame(width: Self.textWidth, alignment: .leading)
        HStack {
            Button {
                page.skip()
                if page.isOver {
                    ended(page)
                }
            } label: {
                Text(
                    "Skip",
                    comment: """
                        A button of the Welcome page's first step, beside Next: passes the page without adding or \
                        making a deck.
                        """)
            }
            nextButton
                .disabled(!page.canGoOn)
        }
        .controlSize(.large)
        .frame(minWidth: Self.textWidth, alignment: .trailing)
    }

    /// One of Ficha's decks as a tile, which a click picks: its emoji, its
    /// name, its description, as it reads, how many cards it brings, and
    /// Preview…, a button of its own over the tile's foot, which the tile
    /// leaves room for; the picked one filled and outlined in the accent, as
    /// How fast?'s chosen pace is.
    private func tile(_ file: FichaDeckFile) -> some View {
        let isPicked = page.pick == .fichaDeck(file.deck)
        return Button {
            page.pickFichaDeck(file.deck)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                if let emoji = file.emoji {
                    Text(verbatim: emoji)
                        .font(.system(size: 24))
                }
                Text(verbatim: file.deck.name)
                    .fontWeight(.semibold)
                    .fixedSize(horizontal: false, vertical: true)
                if let description = file.description {
                    TextAsItReads(description)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Text(
                    "\(file.cardCount) cards",
                    comment: "On a tile of one of Ficha's decks on the Welcome page: how many cards it brings."
                )
                .font(.caption)
                .foregroundStyle(.tertiary)
                // Room for Preview…, which sits over it, outside the
                // button that picks.
                previewLabel
                    .padding(.top, 4)
                    .hidden()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background {
                if isPicked {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(.tint.opacity(colorScheme == .dark ? 0.3 : 0.16))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(.tint, lineWidth: 1)
                        }
                } else {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(.fill.quaternary)
                }
            }
            .contentShape(.rect(cornerRadius: 12))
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
                    "Preview \(file.deck.name)",
                    comment: """
                        What VoiceOver reads for the Preview… button on a tile of one of Ficha's decks on the \
                        Welcome page, with the deck's name.
                        """)
            )
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
    }

    /// Preview…'s title, under a tile's count of cards.
    private var previewLabel: some View {
        Text(
            "Preview…",
            comment: """
                A button on a tile of one of Ficha's decks on the Welcome page: opens a sheet with all the deck's \
                cards, without picking or adding it.
                """
        )
        .font(.caption)
    }

    /// Whether the Preview sheet is open, which closing it by Esc closes in
    /// the state too.
    private var isPreviewing: Binding<Bool> {
        Binding {
            page.preview != nil
        } set: {
            if !$0 {
                page.closePreview()
            }
        }
    }

    /// The Preview sheet, over the first step: the deck's name, its cards as
    /// tiles, the card chosen under them, whole as it scrolls, and Done,
    /// which closes it, on Return and Esc, with the pick as it was: 460
    /// points wide, so it fits inside the page.
    private func previewSheet(_ preview: FichaDeckPreview) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: preview.title)
                .font(.headline)
                .padding(16)
            Divider()
            VStack(spacing: 0) {
                ScrollView {
                    FichaDeckGrid(preview: preview) { index in
                        page.choosePreviewCard(index)
                    } move: { move, tilesPerRow in
                        page.movePreviewChoice(move, tilesPerRow: tilesPerRow)
                    }
                    .padding(16)
                }
                .frame(height: 190)
                Divider()
                Group {
                    if let card = preview.chosenCard {
                        FichaDeckCardView(card: card) { name in
                            preview.image(name)
                        }
                    } else {
                        ContentUnavailableView("No card selected", systemImage: "rectangle.on.rectangle")
                    }
                }
                .frame(height: 140)
            }
            .frame(maxWidth: .infinity)
            Divider()
            HStack {
                Spacer()
                Button {
                    page.closePreview()
                } label: {
                    // A key of its own, since "Done" names other buttons,
                    // which a language may word apart from this one.
                    Text(
                        String(
                            localized: "preview.done", defaultValue: "Done",
                            comment: """
                                The button that closes the Welcome page's Preview sheet of one of Ficha's decks, \
                                back to the decks to pick from.
                                """))
                }
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
            }
            .padding(16)
        }
        .frame(width: 460)
        .onExitCommand {
            page.closePreview()
        }
    }

    /// Make my own deck, and, once it's picked, the field for its name, which
    /// takes the focus, with why the name is refused, under it, as the New
    /// Deck sheet says it.
    private var ownDeck: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(
                isOn: Binding(get: { page.pick == .ownDeck }, set: { page.chooseOwnDeck($0) })
            ) {
                Text(
                    "Make my own deck",
                    comment: "On the Welcome page, after Ficha's decks: the user makes a deck of their own instead."
                )
            }
            .toggleStyle(.button)
            if page.asksForOwnDeckName {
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
                        .font(.callout)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: How fast?

    /// How fast? for the deck picked, with the hint under it, and Back and
    /// Next.
    @ViewBuilder private var howFast: some View {
        if let howFast = page.howFast {
            HowFastQuestion(howFast: howFast) { pace in
                page.chooseHowFastPace(pace)
            } putFirst: { isFirst in
                page.putHowFastFirst(isFirst)
            }
            .frame(width: Self.textWidth, alignment: .leading)
        }
        Text(
            "You can change it later in Settings, under Pace.",
            comment: "On the Welcome page, under How fast?'s paces."
        )
        .font(.callout)
        .foregroundStyle(.secondary)
        .frame(width: Self.textWidth, alignment: .leading)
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
        .frame(minWidth: Self.textWidth, alignment: .trailing)
    }

    /// Next, the default button of the first step and of How fast?; on How
    /// fast?, Continue when the page doesn't ask whether the app opens at
    /// login, since How fast? is then its last step, which Continue ends.
    private var nextButton: some View {
        Button {
            page.goOn()
            if page.isOver {
                ended(page)
            }
        } label: {
            if page.step == .howFast && !page.opening.asks {
                Text(
                    "Continue",
                    comment: """
                        The Welcome page's last button when the app already opens at login, which closes the page: \
                        on How fast?, or on the last step, to try again once getting the deck ready failed.
                        """)
            } else {
                Text("Next", comment: "A button of the Welcome page: on to its next step.")
            }
        }
        .keyboardShortcut(.defaultAction)
    }

    // MARK: The last step

    /// Whether Ficha opens at login, when the page asks it, and the last
    /// button, or buttons. When it doesn't ask, How fast?'s Continue ends the
    /// page, so this step shows only Continue again once getting the deck
    /// ready failed, to try again.
    @ViewBuilder private var openAtLogin: some View {
        if page.opening.asks {
            VStack(alignment: .leading, spacing: 8) {
                Text(
                    "Open \(app.name) when you log in?",
                    comment: "The question on the Welcome page. The name is the app's."
                )
                .font(.headline)
                Text(
                    "\(app.name) shows you cards only while it's open. You can change this later in Settings.",
                    comment: "On the Welcome page, under whether the app opens at login. The name is the app's.")
            }
            .frame(width: Self.textWidth, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        lastButtons
    }

    /// The last buttons, at the page's trailing side, the default one last,
    /// as an alert has them, each as wide as its title, however wide that
    /// makes the page: each ends the page once its answer's work is done.
    private var lastButtons: some View {
        HStack {
            if page.opening.asks {
                Button {
                    answer(.notNow)
                } label: {
                    Text("Not Now", comment: "A button of the Welcome page: the app doesn't open at login.")
                }
                .keyboardShortcut(.cancelAction)
                Button {
                    answer(.openAtLogin)
                } label: {
                    Text("Open at Login", comment: "A button of the Welcome page: the app opens at login.")
                }
                .keyboardShortcut(.defaultAction)
            } else {
                Button {
                    answer(.continued)
                } label: {
                    Text(
                        "Continue",
                        comment: """
                            The Welcome page's last button when the app already opens at login, which closes the \
                            page: on How fast?, or on the last step, to try again once getting the deck ready failed.
                            """)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .controlSize(.large)
        .frame(minWidth: Self.textWidth, alignment: .trailing)
    }

    /// Answers `answer` on the page, and hands it over once that ended it.
    private func answer(_ answer: AppOpening.Answer) {
        page.answer(answer)
        if page.isOver {
            ended(page)
        }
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
