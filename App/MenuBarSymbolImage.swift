import SwiftUI

/// The app's menu-bar icon as an image, for the three places that show it:
/// the menu bar, the widget's header and the Welcome page. The widget
/// compiles this file too, so the image is the same in each. Either kind is
/// a symbol, a template image: it takes the color of the text around it, and
/// its size from the font, as the system's symbols do. Ficha's own is a
/// custom symbol in `App/Symbols.xcassets`, which the app's bundle and the
/// widget extension's each hold, so the main bundle has it in both.
extension Image {
    /// The image of `symbol`, as `AppVariant.menuBarSymbol` names it.
    init(menuBarSymbol symbol: MenuBarSymbol) {
        switch symbol {
        case .systemSymbol(let name):
            self.init(systemName: name)
        case .ownSymbol(let name):
            self.init(name, bundle: .main)
        }
    }
}
