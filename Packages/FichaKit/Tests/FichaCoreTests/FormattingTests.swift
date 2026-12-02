import FichaCore
import Foundation
import Testing

/// Tests on a side's formatting (ADR 0052, #619): the HTML it reads, each
/// mark into its runs and every other tag into its text, as
/// `plainText(fromHTML:)` reads it; the canonical HTML it writes, which
/// reads back as the same formatting, over hand cases and generated ones,
/// each from its own seed, so a case that fails comes out the same when it
/// runs again.
struct FormattingTests {
    /// HTML with marks, the blocks it reads into, and the canonical HTML
    /// they write back.
    static let markedCases: [(html: String, blocks: [Formatting.Block], canonical: String)] = [
        ("<b>Hola</b> mundo", [paragraph(run("Hola", bold: true), run(" mundo"))], "<b>Hola</b> mundo"),
        ("<strong>Hola</strong> mundo", [paragraph(run("Hola", bold: true), run(" mundo"))], "<b>Hola</b> mundo"),
        ("<i>Hola</i>", [paragraph(run("Hola", italic: true))], "<i>Hola</i>"),
        ("<em>Hola</em>", [paragraph(run("Hola", italic: true))], "<i>Hola</i>"),
        ("<i><b>Hola</b></i>", [paragraph(run("Hola", bold: true, italic: true))], "<b><i>Hola</i></b>"),
        ("<B>Ho</B><b>la</b>", [paragraph(run("Hola", bold: true))], "<b>Hola</b>"),
        ("<u><b>x</b></u>", [paragraph(run("x", bold: true))], "<b>x</b>"),
        (colored("color: #f00"), [red(rgb(255, 0, 0))], redHTML("#ff0000")),
        (colored("color: #F008"), [red(rgb(255, 0, 0, 0x88))], redHTML("#ff000088")),
        (colored("color: #336699"), [red(rgb(51, 102, 153))], redHTML("#336699")),
        (colored("color: #33669966"), [red(rgb(51, 102, 153, 0x66))], redHTML("#33669966")),
        (colored("color: rgb(51, 102, 153)"), [red(rgb(51, 102, 153))], redHTML("#336699")),
        (colored("color: rgb(51 102 153)"), [red(rgb(51, 102, 153))], redHTML("#336699")),
        (colored("color: rgba(51, 102, 153, 0.4)"), [red(rgb(51, 102, 153, 0x66))], redHTML("#33669966")),
        (colored("color: rgb(51 102 153 / 40%)"), [red(rgb(51, 102, 153, 0x66))], redHTML("#33669966")),
        (colored("color: rgb(20%, 40%, 60%)"), [red(rgb(51, 102, 153))], redHTML("#336699")),
        (colored("color: hsl(210, 50%, 40%)"), [red(rgb(51, 102, 153))], redHTML("#336699")),
        (colored("color: hsl(210 50% 40%)"), [red(rgb(51, 102, 153))], redHTML("#336699")),
        (colored("color: hsla(210, 50%, 40%, 0.4)"), [red(rgb(51, 102, 153, 0x66))], redHTML("#33669966")),
        (colored("color: RebeccaPurple"), [red(rgb(0x66, 0x33, 0x99))], redHTML("#663399")),
        (colored("color: TEAL"), [red(rgb(0, 0x80, 0x80))], redHTML("#008080")),
        (colored("color: transparent"), [paragraph(run("rojo"))], "rojo"),
        (colored("color: notacolor"), [paragraph(run("rojo"))], "rojo"),
        (colored("text-decoration: underline; color: #f00"), [red(rgb(255, 0, 0))], redHTML("#ff0000")),
        // A block's end breaks the line, as plainText(fromHTML:) reads it.
        (
            "<div style=\"color: #f00\">rojo</div>", [paragraph(run("rojo\n", color: rgb(255, 0, 0)))],
            "<span style=\"color: #ff0000\">rojo<br></span>"
        ),
        (colored("font-family: Georgia, serif"), [paragraph(run("rojo", font: .serif))], styled("font-family: serif")),
        (colored("font-family: 'Helvetica Neue', serif"), [paragraph(run("rojo", font: .serif))],
         styled("font-family: serif")),
        (colored("font-family: ui-serif"), [paragraph(run("rojo", font: .serif))], styled("font-family: serif")),
        (colored("font-family: ui-rounded"), [paragraph(run("rojo", font: .rounded))],
         styled("font-family: ui-rounded")),
        (colored("font-family: monospace"), [paragraph(run("rojo", font: .monospaced))],
         styled("font-family: monospace")),
        (colored("font-family: ui-monospace, Menlo"), [paragraph(run("rojo", font: .monospaced))],
         styled("font-family: monospace")),
        (colored("font-family: system-ui"), [paragraph(run("rojo"))], "rojo"),
        (colored("font-family: -apple-system, serif"), [paragraph(run("rojo"))], "rojo"),
        (colored("font-family: sans-serif"), [paragraph(run("rojo"))], "rojo"),
        (colored("font-size: large"), [paragraph(run("rojo", size: .title))], styled("font-size: large")),
        (colored("font-size: small"), [paragraph(run("rojo", size: .small))], styled("font-size: small")),
        (colored("font-size: medium"), [paragraph(run("rojo"))], "rojo"),
        (colored("font-size: 12px"), [paragraph(run("rojo"))], "rojo"),
        (
            "<span style=\"font-size: small; color: #336699; font-family: monospace\"><i><b>x</b></i></span>",
            [
                paragraph(
                    run("x", bold: true, italic: true, color: rgb(51, 102, 153), font: .monospaced, size: .small))
            ],
            "<span style=\"color: #336699; font-family: monospace; font-size: small\"><b><i>x</i></b></span>"
        ),
        (
            "<ul><li>uno</li><li>dos</li></ul>", [.list(.bulleted, items: [[run("uno")], [run("dos")]])],
            "<ul><li>uno</li><li>dos</li></ul>"
        ),
        (
            "<ol><li>uno</li><li><b>dos</b></li></ol>",
            [.list(.numbered, items: [[run("uno")], [run("dos", bold: true)]])],
            "<ol><li>uno</li><li><b>dos</b></li></ol>"
        ),
        (
            "<UL><LI>uno<LI>dos</UL>", [.list(.bulleted, items: [[run("uno")], [run("dos")]])],
            "<ul><li>uno</li><li>dos</li></ul>"
        ),
        (
            "Antes<ul><li>uno</li></ul>Después",
            [paragraph(run("Antes")), .list(.bulleted, items: [[run("uno")]]), paragraph(run("Después"))],
            "Antes<ul><li>uno</li></ul>Después"
        ),
        ("<ul><li>uno<br>dos</li></ul>", [.list(.bulleted, items: [[run("uno\ndos")]])], "<ul><li>uno<br>dos</li></ul>"),
        ("uno<br>dos", [paragraph(run("uno\ndos"))], "uno<br>dos"),
        ("uno<br/>dos", [paragraph(run("uno\ndos"))], "uno<br>dos"),
        ("uno<BR>dos", [paragraph(run("uno\ndos"))], "uno<br>dos"),
        ("<b>uno<br>dos</b>", [paragraph(run("uno\ndos", bold: true))], "<b>uno<br>dos</b>"),
        ("a &amp; b &lt;c&gt; \"d\"", [paragraph(run("a & b <c> \"d\""))], "a &amp; b &lt;c&gt; \"d\""),
        (
            "<b>&lt;&amp;&gt;</b>", [paragraph(run("<&>", bold: true))], "<b>&lt;&amp;&gt;</b>"
        ),
    ]

    @Test(
        "each mark, bold, italics, a color in each of CSS's syntaxes, a font, a size, a list and a line break, reads into its runs, and its canonical HTML writes back the same",
        .bug(id: 619), arguments: FormattingTests.markedCases)
    func eachMarkReadsAndWritesBack(html: String, blocks: [Formatting.Block], canonical: String) {
        let formatting = Formatting(html: html)

        #expect(formatting.blocks == blocks)
        #expect(formatting.html == canonical)
        #expect(Formatting(html: canonical) == formatting)
        #expect(formatting.plainText == plainText(fromHTML: html))
        #expect(formatting.hasFormatting == hasMarksOrLists(blocks))
    }

    @Test(
        "any other tag, an underline, a block, a link, a script, a superscript or a ruby, becomes its text as plainText(fromHTML:) reads it, with no formatting",
        .bug(id: 619),
        arguments: [
            "<u>sub</u>rayado", "<div>uno</div><div>dos</div>", "<a href=\"https://ficha.example\">enlace</a> y más",
            "antes<script>alert(1)</script> después", "<p>uno</p>dos", "H<sub>2</sub>O", "<ruby>話<rt>はなし</rt></ruby>",
            "<font color=\"red\">rojo</font>", "<!-- nota -->hola", "uno   dos\n tres",
        ])
    func anyOtherTagBecomesItsText(html: String) {
        let formatting = Formatting(html: html)

        #expect(formatting.blocks == [paragraph(run(plainText(fromHTML: html)))])
        #expect(formatting.plainText == plainText(fromHTML: html))
        #expect(!formatting.hasFormatting)
        #expect(Formatting(html: formatting.html) == formatting)
    }

    // Two spaces in a row would collapse into one as HTML is read: the
    // canonical HTML writes them so that they read back.
    @Test("spaces the reader would collapse are written so that they read back", .bug(id: 619))
    func spacesReadBack() {
        let formatting = Formatting(html: "<b>a&nbsp; b</b>&nbsp;&nbsp;c")

        #expect(formatting.plainText == "a  b  c")
        #expect(Formatting(html: formatting.html) == formatting)
        #expect(plainText(fromHTML: formatting.html) == "a  b  c")
    }

    @Test(
        "in every generated case, the formatting HTML reads into has the HTML's plain text, its canonical HTML reads back as the same formatting, and writes back the same",
        .bug(id: 619), .timeLimit(.minutes(1)), arguments: 0..<200)
    func generatedRoundTrips(seed: Int) {
        var generator = HTMLGenerator(seed: seed)
        let html = generator.document()

        let formatting = Formatting(html: html)
        let canonical = formatting.html

        #expect(formatting.plainText == plainText(fromHTML: html), "seed \(seed): \(html)")
        #expect(plainText(fromHTML: canonical) == plainText(fromHTML: html), "seed \(seed): \(html)")
        #expect(Formatting(html: canonical) == formatting, "seed \(seed): \(html)")
        #expect(Formatting(html: canonical).html == canonical, "seed \(seed): \(html)")
    }
}

/// Tests on a card's content whose side comes as HTML (#619): the side's
/// text is the HTML's plain text, which search and duplicates read.
struct SideFromHTMLTests {
    @Test(
        "a side given as HTML holds the HTML's text, whatever text comes with it, and keeps its canonical HTML only when it has formatting",
        .bug(id: 619))
    func aSideGivenAsHTMLHoldsItsText() throws {
        let front = "<strong>Hola</strong>&nbsp;mundo<br><u>de</u> nuevo"
        let back = "<div>Un saludo &amp; otro</div>"

        let content = try #require(
            CardContent(
                type: nil, front: "otra cosa", back: "", tags: [], source: nil, frontHTML: front, backHTML: back))

        #expect(content.front == plainText(fromHTML: front))
        #expect(content.front == "Hola mundo\nde nuevo")
        #expect(content.frontHTML == "<b>Hola</b> mundo<br>de nuevo")
        #expect(content.back == "Un saludo & otro")
        #expect(content.backHTML == nil)
        #expect(
            CardContent(type: nil, front: "", back: "Un saludo.", tags: [], source: nil, frontHTML: "<b> </b><br>")
                == nil)
    }
}

/// Tests on a color's night variant (#619): in dark mode a color lightens,
/// the same hue, until it reads on the dark card at 4.5:1, by WCAG 2's
/// contrast ratio, over colors made by hand and generated ones, each from its
/// own seed.
struct NightColorTests {
    @Test("the dark card is macOS's dark window background, #1e1e1e", .bug(id: 619))
    func theDarkCard() {
        #expect(Formatting.Color.darkCard == Formatting.Color(red: 0x1E, green: 0x1E, blue: 0x1E))
    }

    @Test(
        "black, navy, blue, dark red and a dark grey lighten until they read on the dark card, and white and yellow stay as they are",
        .bug(id: 619),
        arguments: [
            (Formatting.Color(red: 0, green: 0, blue: 0), false),
            (Formatting.Color(red: 0, green: 0, blue: 0x80), false),
            (Formatting.Color(red: 0, green: 0, blue: 0xFF), false),
            (Formatting.Color(red: 0x80, green: 0, blue: 0), false),
            (Formatting.Color(red: 0x40, green: 0x40, blue: 0x40), false),
            (Formatting.Color(red: 0xFF, green: 0xFF, blue: 0xFF), true),
            (Formatting.Color(red: 0xFF, green: 0xFF, blue: 0), true),
        ])
    func handMadeColors(color: Formatting.Color, alreadyReads: Bool) {
        let night = color.nightVariant

        #expect(contrastRatio(night, .darkCard) >= 4.5)
        #expect((night == color) == alreadyReads)
        #expect(hasTheSameHue(night, as: color))
    }

    @Test(
        "in every generated case, a color's night variant reads at 4.5:1 or more on the dark card, keeps its hue and saturation, and is the color itself when it already reads",
        .bug(id: 619), arguments: 0..<200)
    func generatedColors(seed: Int) {
        var random = SeededGenerator(seed: seed)
        let color = Formatting.Color(
            red: .random(in: 0...255, using: &random), green: .random(in: 0...255, using: &random),
            blue: .random(in: 0...255, using: &random))

        let night = color.nightVariant

        #expect(contrastRatio(night, .darkCard) >= 4.5, "seed \(seed): \(color)")
        #expect(hasTheSameHue(night, as: color), "seed \(seed): \(color) became \(night)")
        #expect(night.alpha == color.alpha, "seed \(seed)")
        if contrastRatio(color, .darkCard) >= 4.5 {
            #expect(night == color, "seed \(seed): \(color)")
        }
    }
}

// MARK: - Making formatting

private func run(
    _ text: String, bold: Bool = false, italic: Bool = false, color: Formatting.Color? = nil,
    font: Formatting.FontDesign = .system, size: Formatting.TextSize = .body
) -> Formatting.Run {
    Formatting.Run(text, marks: Formatting.Marks(isBold: bold, isItalic: italic, color: color, font: font, size: size))
}

private func paragraph(_ runs: Formatting.Run...) -> Formatting.Block {
    .paragraph(runs)
}

private func rgb(_ red: UInt8, _ green: UInt8, _ blue: UInt8, _ alpha: UInt8 = 255) -> Formatting.Color {
    Formatting.Color(red: red, green: green, blue: blue, alpha: alpha)
}

/// "rojo" in a span with `style`.
private func colored(_ style: String) -> String {
    "<span style=\"\(style)\">rojo</span>"
}

/// "rojo" as a span with `style` writes it in canonical HTML.
private func styled(_ style: String) -> String {
    colored(style)
}

/// A paragraph of "rojo" in `color`.
private func red(_ color: Formatting.Color) -> Formatting.Block {
    paragraph(run("rojo", color: color))
}

/// "rojo" in `hex` as canonical HTML writes it.
private func redHTML(_ hex: String) -> String {
    colored("color: \(hex)")
}

/// Whether a run of `blocks` has a mark, or one of them is a list.
private func hasMarksOrLists(_ blocks: [Formatting.Block]) -> Bool {
    blocks.contains { block in
        switch block {
        case .list:
            return true
        case .paragraph(let runs):
            return runs.contains { $0.marks != Formatting.Marks() }
        }
    }
}

/// HTML a seed makes: text, with spaces, no-break spaces, line breaks and
/// character references, marked with bold, italics and spans of colors in
/// each syntax, fonts, sizes and properties Ficha doesn't know, among lists,
/// line breaks and tags Ficha reads as text, nested up to three deep.
private struct HTMLGenerator {
    private var random: SeededGenerator

    init(seed: Int) {
        random = SeededGenerator(seed: seed)
    }

    private static let words = ["hola", "mundo", "año", "café", "a &amp; b", "&lt;x&gt;", "\"citas\"", "H₂O"]
    private static let separators = [" ", "  ", "&nbsp;", "\n", " &nbsp; ", "<br>"]
    private static let named = ["red", "RebeccaPurple", "teal", "orange", "transparent"]
    private static let fonts = [
        "serif", "ui-rounded", "monospace", "ui-monospace, Menlo", "system-ui", "Georgia, serif", "sans-serif",
    ]
    private static let sizes = ["large", "small", "medium", "12px"]

    /// A document, which starts with a word, so it always shows text.
    mutating func document() -> String {
        var html = word()
        for _ in 0..<Int.random(in: 1...3, using: &random) {
            html += Bool.random(using: &random) ? list() : inline(depth: 0)
        }
        return html
    }

    private mutating func list() -> String {
        let tag = Bool.random(using: &random) ? "ul" : "ol"
        var html = "<\(tag)>"
        for _ in 0..<Int.random(in: 1...3, using: &random) {
            html += "<li>" + word() + inline(depth: 1) + "</li>"
        }
        return html + "</\(tag)>"
    }

    private mutating func inline(depth: Int) -> String {
        var html = ""
        for _ in 0..<Int.random(in: 1...4, using: &random) {
            switch Int.random(in: 0..<6, using: &random) {
            case 0, 1:
                html += text()
            case 2:
                html += "<br>"
            default:
                if depth < 3 {
                    let (open, close) = element()
                    html += open + inline(depth: depth + 1) + close
                } else {
                    html += text()
                }
            }
        }
        return html
    }

    private mutating func word() -> String {
        Self.words[Int.random(in: 0..<Self.words.count, using: &random)]
    }

    private mutating func text() -> String {
        var html = Bool.random(using: &random) ? separator() : ""
        for _ in 0..<Int.random(in: 1...3, using: &random) {
            html += word() + (Bool.random(using: &random) ? separator() : "")
        }
        return html
    }

    private mutating func separator() -> String {
        Self.separators[Int.random(in: 0..<Self.separators.count, using: &random)]
    }

    /// An element's opening and closing tags.
    private mutating func element() -> (String, String) {
        switch Int.random(in: 0..<10, using: &random) {
        case 0: ("<b>", "</b>")
        case 1: ("<strong>", "</strong>")
        case 2: ("<i>", "</i>")
        case 3: ("<em>", "</em>")
        case 4: ("<u>", "</u>")
        case 5: ("<div>", "</div>")
        case 6: ("<a href=\"https://ficha.example\">", "</a>")
        case 7: ("<sub>", "</sub>")
        default: ("<span style=\"\(style())\">", "</span>")
        }
    }

    private mutating func style() -> String {
        var declarations: [String] = []
        if Bool.random(using: &random) {
            declarations.append("color: " + color())
        }
        if Bool.random(using: &random) {
            declarations.append("font-family: " + Self.fonts[Int.random(in: 0..<Self.fonts.count, using: &random)])
        }
        if Bool.random(using: &random) {
            declarations.append("font-size: " + Self.sizes[Int.random(in: 0..<Self.sizes.count, using: &random)])
        }
        if Int.random(in: 0..<4, using: &random) == 0 {
            declarations.append("text-decoration: underline")
        }
        if declarations.isEmpty {
            declarations.append("color: " + color())
        }
        declarations.shuffle(using: &random)
        return declarations.joined(separator: "; ")
    }

    private mutating func color() -> String {
        let red = Int.random(in: 0...255, using: &random)
        let green = Int.random(in: 0...255, using: &random)
        let blue = Int.random(in: 0...255, using: &random)
        switch Int.random(in: 0..<6, using: &random) {
        case 0: return "#" + [red, green, blue].map(twoHexDigits).joined()
        case 1: return "#" + [red, green, blue].map(twoHexDigits).joined().uppercased()
        case 2: return "#" + [red, green, blue].map { String($0 >> 4, radix: 16) }.joined()
        case 3: return "rgb(\(red), \(green), \(blue))"
        case 4: return "rgba(\(red) \(green) \(blue) / 40%)"
        default: return Self.named[Int.random(in: 0..<Self.named.count, using: &random)]
        }
    }
}

/// `value`, from 0 to 255, as two hexadecimal digits.
private func twoHexDigits(_ value: Int) -> String {
    let digits = String(value, radix: 16)
    return digits.count == 1 ? "0" + digits : digits
}

// MARK: - Contrast and hue, by WCAG 2's and CSS's formulas

/// The color's relative luminance, by WCAG 2.
private func relativeLuminance(_ color: Formatting.Color) -> Double {
    func linear(_ channel: UInt8) -> Double {
        let value = Double(channel) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
}

/// The contrast ratio of two colors, by WCAG 2: 1 to 21.
private func contrastRatio(_ first: Formatting.Color, _ second: Formatting.Color) -> Double {
    let (one, other) = (relativeLuminance(first), relativeLuminance(second))
    return (max(one, other) + 0.05) / (min(one, other) + 0.05)
}

/// The color's hue, in degrees, its saturation and its lightness, from 0 to
/// 1, in HSL.
private func hsl(of color: Formatting.Color) -> (hue: Double, saturation: Double, lightness: Double) {
    let red = Double(color.red) / 255
    let green = Double(color.green) / 255
    let blue = Double(color.blue) / 255
    let highest = max(red, green, blue)
    let lowest = min(red, green, blue)
    let lightness = (highest + lowest) / 2
    let chroma = highest - lowest
    guard chroma > 0 else {
        return (0, 0, lightness)
    }
    let saturation = chroma / (1 - abs(2 * lightness - 1))
    let hue: Double
    if highest == red {
        hue = 60 * ((green - blue) / chroma).truncatingRemainder(dividingBy: 6)
    } else if highest == green {
        hue = 60 * ((blue - red) / chroma + 2)
    } else {
        hue = 60 * ((red - green) / chroma + 4)
    }
    return (hue < 0 ? hue + 360 : hue, saturation, lightness)
}

/// The channels, from 0 to 255, of the color with this hue, saturation and
/// lightness in HSL.
private func channels(hue: Double, saturation: Double, lightness: Double) -> [Double] {
    let chroma = (1 - abs(2 * lightness - 1)) * saturation
    let section = hue / 60
    let second = chroma * (1 - abs(section.truncatingRemainder(dividingBy: 2) - 1))
    let sides: [Double]
    if section < 1 {
        sides = [chroma, second, 0]
    } else if section < 2 {
        sides = [second, chroma, 0]
    } else if section < 3 {
        sides = [0, chroma, second]
    } else if section < 4 {
        sides = [0, second, chroma]
    } else if section < 5 {
        sides = [second, 0, chroma]
    } else {
        sides = [chroma, 0, second]
    }
    let lowest = lightness - chroma / 2
    return sides.map { ($0 + lowest) * 255 }
}

/// Whether `night` is `color`'s hue and saturation at its own lightness,
/// within the rounding of each channel to a whole number: a grey stays grey.
private func hasTheSameHue(_ night: Formatting.Color, as color: Formatting.Color) -> Bool {
    let original = hsl(of: color)
    let expected = channels(hue: original.hue, saturation: original.saturation, lightness: hsl(of: night).lightness)
    let actual = [night.red, night.green, night.blue].map { Double($0) }
    return zip(expected, actual).allSatisfy { abs($0 - $1) <= 2 }
}

/// SplitMix64: numbers that look random, the same for the same seed in
/// every run.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: Int) {
        state = UInt64(truncatingIfNeeded: seed)
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }
}
