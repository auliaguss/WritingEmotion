import SwiftUI

/// Fixed warm palette matching the Figma design — intentionally not dark-mode adaptive.
/// How to use Color extension: Color.fromHex("#1F2421")
enum Theme {
    static let background = Color.fromHex("#FFE59E")
    static let card = Color.fromHex("#F5F2E8")
    static let ink = Color.fromHex("#482615")
    static let inkMuted = Color.fromHex("#482615").opacity(0.65)
    static let accent = Color.fromHex("#A3541A")
    static let tipFill = Color.fromHex("#A3541A")
    static let tipText = Color.fromHex("#F5F2E8")
    static let error = Color.fromHex("#C5392E")
    static let overlay = Color.black.opacity(0.35)
}
