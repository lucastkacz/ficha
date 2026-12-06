import AppKit
import FichaCore
import FichaData
import SwiftUI

extension Optional where Wrapped == Result<Data, EngineError> {
    /// Whether `SideImage` shows it as a picture, or nothing while it isn't
    /// read, rather than saying, as text, that it couldn't be read.
    var showsAsAPicture: Bool {
        switch self {
        case .success(let data): SideImage.picture(from: data) != nil
        case .failure: false
        case nil: true
        }
    }
}

/// The image on a side of a card, as the review panel and the Cards window
/// show it: fitted to the width it's offered, never wider than the image
/// itself at the app's size nor taller than `maximumHeight`, its height
/// following its width, so a panel or a column sizes it as it sizes text. So a
/// small image grows with the card, as in Anki's zoom, less sharp past its own
/// size. It sits centered in that width, so a card looks the same in the
/// review panel, the Cards window and a preview of Ficha's decks, while its
/// text stays at the leading edge (ADR 0053). When it couldn't be read, it
/// says so instead, at the leading edge, as text.
struct SideImage: View {
    /// The image, as a JPEG or a PNG, or why it couldn't be read, or nil
    /// while it isn't read.
    let image: Result<Data, EngineError>?
    /// The tallest it shows.
    var maximumHeight: CGFloat = .infinity
    /// Whether it sits centered in the width it's offered, as a card's side
    /// shows it, or at its leading edge, as the card form's well holds it,
    /// with its Remove button on its corner.
    var isCentered = true
    @Environment(\.appSize) private var appSize

    var body: some View {
        switch image {
        case .success(let data):
            if let picture = Self.picture(from: data) {
                FittedImage(size: picture.size, maximumHeight: maximumHeight, appSize: appSize) {
                    Image(nsImage: picture)
                        .resizable()
                        .clipShape(.rect(cornerRadius: 6))
                }
                .accessibilityElement()
                .accessibilityLabel(Text("Image", comment: "The accessibility label of an image on a card's side."))
                .frame(maxWidth: isCentered ? .infinity : nil)
            } else {
                unreadable(EngineError.notAnImage.localizedDescription)
            }
        case .failure(let error):
            unreadable(error.localizedDescription)
        case nil:
            EmptyView()
        }
    }

    /// The picture `data` holds, or nil where it's no image, or one with no
    /// width or height, which shows as text instead.
    static func picture(from data: Data) -> NSImage? {
        guard let picture = NSImage(data: data), picture.size.width > 0, picture.size.height > 0 else {
            return nil
        }
        return picture
    }

    /// That the image couldn't be shown, and why.
    private func unreadable(_ why: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Couldn't show this image.", comment: "In place of an image on a card's side that can't be read.")
                Text(why)
                    .scaledFont(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } icon: {
            Image(systemName: "photo.badge.exclamationmark")
        }
        .foregroundStyle(.secondary)
    }
}

/// Sizes a resizable image of `size` to the width it's offered, or less, so
/// it's never wider than `size` at `appSize` nor taller than `maximumHeight`,
/// keeping its proportions: its height follows its width, as a text's does,
/// which the review panel needs to fit a card without scrolling it (#215).
/// Below 100% it takes less of the width it's offered too, as the rest of the
/// card shrinks in a panel that stays as wide.
private struct FittedImage: Layout {
    let size: CGSize
    let maximumHeight: CGFloat
    let appSize: CardSize

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ratio = size.width / size.height
        let ownWidth = appSize.scaled(size.width)
        let offered = proposal.width.map { appSize.imageWidthLimit(offered: $0) } ?? ownWidth
        let width = min(offered, ownWidth, maximumHeight * ratio)
        return CGSize(width: width, height: width / ratio)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}
