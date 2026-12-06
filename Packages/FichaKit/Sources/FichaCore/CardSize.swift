/// The app's size: how large the text, the rows, the symbols and the cards
/// show in every window, from 80% to 200% by 10%, as Anki's zoom goes by 10%
/// a step (ADR 0056). The app has one, this Mac's own, which ⌘+, ⌘− and ⌘0
/// change from any of its windows. The limits, the panel widening with it and
/// the grid's tiles growing with it are our own. The app keeps it and draws
/// with it; its arithmetic is here so it's tested.
public struct CardSize: Sendable, Hashable {
    private static let smallest = 80
    private static let largest = 200
    private static let gap = 10
    /// The least width of a tile of the Cards window's grid at 100%.
    private static let normalTileWidth = 112.0
    /// The space between two tiles of the grid, at every size.
    public static let tileSpacing = 10.0

    /// The size the app shows at until the user changes it.
    public static let normal = CardSize(step: 100)
    /// Every size, smallest first.
    public static let steps = stride(from: smallest, through: largest, by: gap).map(CardSize.init(step:))

    /// The size as a percentage of the normal one, always one of the steps.
    public let percent: Int

    /// The size a stored percent says, or nil for anything that isn't a step.
    public init?(percent: Int) {
        guard (Self.smallest...Self.largest).contains(percent), percent % Self.gap == 0 else {
            return nil
        }
        self.percent = percent
    }

    /// The size of a percent already known to be a step.
    private init(step percent: Int) {
        self.percent = percent
    }

    /// The next size up, or this one at the largest.
    public var larger: CardSize {
        percent < Self.largest ? CardSize(step: percent + Self.gap) : self
    }

    /// The next size down, or this one at the smallest.
    public var smaller: CardSize {
        percent > Self.smallest ? CardSize(step: percent - Self.gap) : self
    }

    /// `length`, in points, at this size.
    public func scaled(_ length: Double) -> Double {
        length * Double(percent) / 100
    }

    /// The review panel's width: 400 pt up to 100%, since below it its
    /// controls stay at macOS's regular size and have to fit, and 400 pt
    /// times the size above it.
    public var panelWidth: Double {
        max(400, scaled(400))
    }

    /// The review panel's width on a screen whose visible width is
    /// `visible`: `panelWidth`, never past it.
    public func panelWidth(within visible: Double) -> Double {
        min(panelWidth, visible)
    }

    /// The tallest a side's image shows in the review panel, whose tallest is
    /// `panelTallest`, as this size asks: a third of that, so a card with an
    /// image on each side and a line or two of text on each fits without
    /// scrolling at 100%, and never more than 280 pt, at this size, and never
    /// past the panel's tallest, so all of it can be seen by scrolling. Above
    /// 100%, the image gives way to its card's text where the card wouldn't
    /// fit (`imageHeight(panelTallest:restOfCard:pictures:)`).
    public func imageHeightLimit(panelTallest: Double) -> Double {
        min(scaled(min(280, panelTallest / 3)), panelTallest)
    }

    /// The tallest a side's picture shows in the review panel, whose tallest
    /// is `panelTallest`, on a card with `pictures` pictures, one, or one on
    /// each side, whose rest, all the panel shows of it once flipped but its
    /// pictures, takes `restOfCard` (ADR 0057): what this size asks
    /// (`imageHeightLimit(panelTallest:)`) while the whole card fits; when it
    /// doesn't, the room the rest leaves, shared by its pictures, half each,
    /// so the picture gives way to the text, which keeps the size the user
    /// chose, in whole points, rounded down, so the card's height, added up
    /// in another order, doesn't come out a hair past the panel's tallest;
    /// and never under its height at 100% (provisional), past which the card
    /// scrolls. Under 100%, or with no picture, what this size asks. The
    /// floor, the share and the rounding are our own.
    public func imageHeight(panelTallest: Double, restOfCard: Double, pictures: Int) -> Double {
        let asked = imageHeightLimit(panelTallest: panelTallest)
        guard percent > 100, pictures > 0 else {
            return asked
        }
        let floor = CardSize.normal.imageHeightLimit(panelTallest: panelTallest)
        let room = (panelTallest - restOfCard) / Double(pictures)
        return max(floor, room >= asked ? asked : room.rounded(.down))
    }

    /// The widest a side's image shows when it's offered `offered`: the image
    /// shrinks below 100% with the rest of the card, in a panel that stays
    /// 400 pt wide, and doesn't grow past what it's offered above it.
    public func imageWidthLimit(offered: Double) -> Double {
        min(offered, scaled(offered))
    }

    /// The least width of a tile of the Cards window's grid at this size:
    /// 112 pt times the size, so fewer tiles fit a row as it grows.
    public var tileWidth: Double {
        scaled(Self.normalTileWidth)
    }

    /// How many tiles a row of the Cards window's grid fits in `width` at
    /// this size, `tileSpacing` apart, at least one.
    public func tilesPerRow(width: Double) -> Int {
        max(1, Int((width + Self.tileSpacing) / (tileWidth + Self.tileSpacing)))
    }
}

/// A key that changes the app's size, held with ⌘: + and = make it larger,
/// since + takes Shift on a keyboard like the US one, - makes it smaller, and
/// 0 returns it to normal, as Anki's Zoom In, Zoom Out and Reset Zoom. AppKit
/// and SwiftUI match a shortcut by what its key types without ⌘, which is ٠ on
/// the number row's 0 key in Arabic and ㄢ in Zhuyin. So a press of ⌘ alone
/// stands for what its layout types with ⌘, the one macOS's ⌘ shortcuts take on
/// that layout, as for `LetterKey`, and a press of ⌘ and Shift for what its
/// layout types with Shift, since + takes Shift on a US keyboard, = on a German
/// one, and 0 on a French or an Italian one, where ⌘ alone still types à or é.
/// macOS's own layouts for the twelve languages Ficha came in before ADR 0036
/// type all four keys this way, as `UCKeyTranslate` read them. This rule is
/// our own. The app watches for the keys itself; this rule is here so
/// it's tested.
public enum CardSizeKey: Character, CaseIterable, Sendable {
    case plus = "+"
    case equals = "="
    case minus = "-"
    case zero = "0"

    /// The key a press held with ⌘ stands for, from what its layout types with
    /// the press's Shift and without ⌘, `typed`, and what it types with ⌘ and
    /// without Shift, `typedWithCommand`; or nil when that's none of these.
    public init?(typed: String, typedWithCommand: String, isShiftHeld: Bool) {
        let standsFor = isShiftHeld ? typed : typedWithCommand
        guard standsFor.count == 1, let character = standsFor.first else {
            return nil
        }
        self.init(rawValue: character)
    }

    /// What the key makes of `size`, which stays as it is at a limit.
    public func applied(to size: CardSize) -> CardSize {
        switch self {
        case .plus, .equals: size.larger
        case .minus: size.smaller
        case .zero: .normal
        }
    }
}

/// The app's size as this Mac's preferences kept it, as its percent, or nil
/// where nothing is kept or what is can't be read: the app's own, and the
/// review panel's card size a build before ADR 0056 kept. The Cards window's
/// an older build kept (#605) goes unread.
public struct KeptSizes: Sendable, Hashable {
    /// The app's size.
    public var app: Int?
    /// Whether this Mac keeps the app's own size, whether it can be read or
    /// not.
    public var keepsApp: Bool
    /// The review panel's card size, an older build's.
    public var reviewPanel: Int?

    /// What this Mac kept, `keepsApp` being whether `app` is there unless
    /// given.
    public init(app: Int? = nil, keepsApp: Bool? = nil, reviewPanel: Int? = nil) {
        self.app = app
        self.keepsApp = keepsApp ?? (app != nil)
        self.reviewPanel = reviewPanel
    }
}

extension CardSize {
    /// The app's size from what this Mac kept, and what it keeps from now on:
    /// the app's own, once it kept one, even one that can't be read; before,
    /// on the first run of a build with one size, the review panel's card
    /// size an older build kept (ADR 0056, provisional). A kept percent that
    /// can't be read, or isn't a step, reads as 100%, which keeps nothing.
    public static func moved(from kept: KeptSizes) -> (size: CardSize, kept: KeptSizes) {
        let percent = kept.keepsApp ? kept.app : kept.reviewPanel
        let size = percent.flatMap(CardSize.init(percent:)) ?? .normal
        return (size, KeptSizes(app: size == .normal ? nil : size.percent))
    }

    /// Whether the app's controls show a step larger, at `ControlSize.large`,
    /// from 130% up (ADR 0056, provisional): one step alone, since
    /// `extraLarge` is large off visionOS.
    public var controlsStepUp: Bool {
        percent >= 130
    }
}

/// A width and a height, in points.
public struct WindowArea: Sendable, Hashable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

/// A window of the app whose size, at 100%, is fixed, and grows with the app's
/// size.
public enum SizedWindow: Sendable, CaseIterable {
    /// The Cards window, at its first opening.
    case cardsWindow
    /// The Cards window at its least.
    case cardsWindowLeast
    /// The Welcome page, on each of its steps.
    case welcomePage
    /// Diagnostics.
    case diagnostics
    /// Photo credits, a sheet over Settings.
    case photoCredits
    /// The Statistics window (ADR 0058), wide enough for its numbers, its
    /// calendar and Hardest cards, or Show All's list, with the card chosen
    /// whole beside them (#683): as wide as the Cards window, so the list's
    /// five columns fit whole at 100% beside the card's 340 points, its
    /// Card column with room for a name.
    case statistics

    /// Its size at 100%.
    public var normal: WindowArea {
        switch self {
        case .cardsWindow: WindowArea(width: 1120, height: 640)
        case .cardsWindowLeast: WindowArea(width: 880, height: 440)
        case .welcomePage: WindowArea(width: 732, height: 590)
        case .diagnostics: WindowArea(width: 460, height: 520)
        case .photoCredits: WindowArea(width: 460, height: 320)
        case .statistics: WindowArea(width: 1120, height: 600)
        }
    }

    /// Its size at `size`, within `visible`, the visible frame of its screen
    /// (`CardSize.windowSize(_:within:)`), but Photo credits', whose height
    /// stays its 320 points at 100%, Settings' least (`SettingsHeight.floor`),
    /// so the sheet is never taller than the Settings window it opens over,
    /// while its width grows and its list scrolls.
    public func size(at size: CardSize, within visible: WindowArea) -> WindowArea {
        let grown = size.windowSize(normal, within: visible)
        guard self == .photoCredits else { return grown }
        return WindowArea(width: grown.width, height: min(normal.height, visible.height))
    }
}

extension CardSize {
    /// A window's size at this size, from `normal`, its size at 100%: grown
    /// with it, but never past `visible`, the visible frame of the window's
    /// screen, on either side, where its content scrolls (ADR 0056).
    public func windowSize(_ normal: WindowArea, within visible: WindowArea) -> WindowArea {
        WindowArea(
            width: min(scaled(normal.width), visible.width), height: min(scaled(normal.height), visible.height))
    }

    /// The largest size up to this one at which a window whose size at 100% is
    /// `normal` fits `visible`, the visible frame of its screen, whole: this
    /// size, or the largest step below it at which it fits, and 80% on a
    /// screen too small for any, as the Welcome page grows up to the largest
    /// that fits its screen (ADR 0056).
    public func largestFitting(_ normal: WindowArea, within visible: WindowArea) -> CardSize {
        var size = self
        while size != size.smaller,
            size.scaled(normal.width) > visible.width || size.scaled(normal.height) > visible.height
        {
            size = size.smaller
        }
        return size
    }
}
