import Foundation

/// What a card holds, and the one check of what a valid card is, wherever it
/// comes from: adding cards with `ficha add`, fixing or editing a card,
/// creating one, and the sample cards. A new way in, such as a form or an
/// import, builds one too, and never writes a card's content around it, so
/// that no way in lets in a card another refuses. Each side, the front and
/// the back, holds text, an image, a sound, or any of them together, one image
/// and one sound at most: an image or a sound Ficha already holds, by its
/// name. A side's text may have its formatting (ADR 0052, #619), kept as
/// canonical HTML beside the text, which is the HTML's plain text. It cleans
/// the content up the same way each time: its type, if it has one, its sides'
/// text, and its source, without surrounding spaces or line breaks, and its
/// tags as `TagPath.normalized(_:)` writes them, each level so, without the
/// empty ones. A tag or source left blank is no tag or source, and a side's
/// text left blank is none, with no formatting.
public struct CardContent: Sendable, Equatable {
    /// Its type, or nil when it has none.
    public let type: CardType?
    /// The front's text, or empty when the front holds only an image or a
    /// sound.
    public let front: String
    /// The back's text, or empty when the back holds only an image or a
    /// sound.
    public let back: String
    public let tags: [String]
    public let source: String?
    /// The front's image, or nil when it has none.
    public let frontImage: ImageName?
    /// The back's image, or nil when it has none.
    public let backImage: ImageName?
    /// The front's sound, or nil when it has none.
    public let frontSound: SoundName?
    /// The back's sound, or nil when it has none.
    public let backSound: SoundName?
    /// The front's formatting as canonical HTML (`Formatting.html`), or nil
    /// when the front has none.
    public private(set) var frontHTML: String?
    /// The back's formatting as canonical HTML, or nil when the back has
    /// none.
    public private(set) var backHTML: String?

    /// What these fields make, or nil when a side, the front or the back, has
    /// neither text, an image nor a sound, since a card needs both sides. A
    /// nil type is no type. A side given as HTML, `frontHTML` or
    /// `backHTML`, has the HTML's plain text as its text, whatever text is
    /// given for it, and keeps its canonical HTML when it has formatting.
    public init?(
        type: CardType?,
        front: String,
        back: String,
        tags: [String],
        source: String?,
        frontImage: ImageName? = nil,
        backImage: ImageName? = nil,
        frontSound: SoundName? = nil,
        backSound: SoundName? = nil,
        frontHTML: String? = nil,
        backHTML: String? = nil
    ) {
        let front = Self.side(front, html: frontHTML)
        let back = Self.side(back, html: backHTML)
        guard !Self.isBlank(front.text, image: frontImage, sound: frontSound),
            !Self.isBlank(back.text, image: backImage, sound: backSound)
        else {
            return nil
        }
        self.type = type
        self.front = nonBlank(front.text) ?? ""
        self.back = nonBlank(back.text) ?? ""
        self.tags = tags.compactMap(TagPath.normalized)
        self.source = nonBlank(source)
        self.frontImage = frontImage
        self.backImage = backImage
        self.frontSound = frontSound
        self.backSound = backSound
        self.frontHTML = front.html
        self.backHTML = back.html
    }

    /// A side's text, `text`, or the plain text of its HTML, `html`, when
    /// it's given, with the HTML's canonical writing when it has formatting
    /// and its text isn't blank, or else none. The formatting leaves out the
    /// spaces and line breaks around its text, as the side's text does, so
    /// a `<div>` or a `<br>` at its end leaves no line break in it.
    private static func side(_ text: String, html: String?) -> (text: String, html: String?) {
        guard let html else {
            return (text, nil)
        }
        let formatting = Formatting(html: html).trimmed
        let text = plainText(fromHTML: html)
        return (text, formatting.hasFormatting && !isBlank(text) ? formatting.html : nil)
    }

    /// Whether `html`, a side's canonical HTML, is the formatting of `text`,
    /// the side's text as a card keeps it: its plain text, without the
    /// spaces and line breaks around it, is `text`. The canonical HTML of a
    /// side's formatting has none around its text, but the line break a
    /// list's end makes when the side ends with a list. A device that knows no
    /// HTML can change a side's text and leave its HTML behind, which then
    /// is no longer the side's.
    public static func isFormatting(_ html: String, of text: String) -> Bool {
        (nonBlank(plainText(fromHTML: html)) ?? "") == text
    }

    /// Whether `side`'s text, a front's or a back's, is blank by the rule
    /// `init` follows, for fields to say which side keeps them from making a
    /// card while it has no image nor sound.
    public static func isBlank(_ side: String) -> Bool {
        nonBlank(side) == nil
    }

    /// Whether a side with `text`, `image` and `sound`, or none, is blank by
    /// the rule `init` follows: it has neither text, an image nor a sound.
    public static func isBlank(_ text: String, image: ImageName?, sound: SoundName?) -> Bool {
        isBlank(text) && image == nil && sound == nil
    }

    /// The images on its sides, each once.
    public var images: Set<ImageName> {
        Set([frontImage, backImage].compactMap(\.self))
    }

    /// The sounds on its sides, each once.
    public var sounds: Set<SoundName> {
        Set([frontSound, backSound].compactMap(\.self))
    }

    /// This content with the images and sounds given in place of its own,
    /// where they aren't nil: as a card fixed with a content alone keeps its
    /// own images and sounds. Each side keeps its text, so
    /// it's never blank.
    public func keepingFiles(
        frontImage: ImageName?, backImage: ImageName?, frontSound: SoundName?, backSound: SoundName?
    ) -> CardContent {
        CardContent(
            checked: self, frontImage: frontImage ?? self.frontImage, backImage: backImage ?? self.backImage,
            frontSound: frontSound ?? self.frontSound, backSound: backSound ?? self.backSound)
    }

    /// This content for a way in that doesn't give a side's HTML, an edit
    /// in the Cards window given no formatting, `ficha fix` without
    /// `"html": true` or `Engine.fix(_:with:)` with a content, to a card
    /// whose sides were
    /// `front` and `back`, with their HTML `frontHTML` and `backHTML`: a
    /// side with no HTML of its own and the same text keeps the card's HTML,
    /// and a side whose text changed has none.
    public func keepingFormatting(
        front: String, frontHTML: String?, back: String, backHTML: String?
    ) -> CardContent {
        var content = self
        if content.frontHTML == nil, content.front == front {
            content.frontHTML = frontHTML
        }
        if content.backHTML == nil, content.back == back {
            content.backHTML = backHTML
        }
        return content
    }

    /// This content with `front` and `back` as its sides' formatting, in
    /// place of what it held, for a way in that edits a side's formatting
    /// beside its text, the Cards window's form and editor: nil, a side
    /// with no formatting, or a formatting whose plain text isn't the
    /// side's text (`isFormatting(_:of:)`), leaves the side with none,
    /// whatever the card had. Each side keeps its text, so it's never
    /// blank.
    public func withFormatting(front: Formatting?, back: Formatting?) -> CardContent {
        var content = self
        content.frontHTML = Self.html(of: front, for: self.front)
        content.backHTML = Self.html(of: back, for: self.back)
        return content
    }

    /// The canonical HTML of `formatting`, without the spaces and line
    /// breaks around its text, as a side keeps it, when it has formatting
    /// and is the formatting of `text`, a side's text as a card keeps it;
    /// or else nil.
    private static func html(of formatting: Formatting?, for text: String) -> String? {
        guard let formatting = formatting?.trimmed, formatting.hasFormatting, !isBlank(text) else {
            return nil
        }
        let html = formatting.html
        return isFormatting(html, of: text) ? html : nil
    }

    /// `content` with these images and sounds, which leave no side blank,
    /// since each replaces one or keeps it.
    private init(
        checked content: CardContent, frontImage: ImageName?, backImage: ImageName?, frontSound: SoundName?,
        backSound: SoundName?
    ) {
        type = content.type
        front = content.front
        back = content.back
        tags = content.tags
        source = content.source
        self.frontImage = frontImage
        self.backImage = backImage
        self.frontSound = frontSound
        self.backSound = backSound
        frontHTML = content.frontHTML
        backHTML = content.backHTML
    }
}
