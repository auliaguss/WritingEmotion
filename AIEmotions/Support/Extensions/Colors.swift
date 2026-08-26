//
//  Colors.swift
//  AIEmotions
//
//  Created by Gusti Sandyaga Putra Wardhana on 25/08/26.
//

import SwiftUI

// Helper to convert Hex to Color

/// Example of how to use:
/// Color.fromHex("#1F2421")
extension Color {
    static func fromHex(_ hex: String) -> Color {
        var cleanHex = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleanHex.hasPrefix("#") {
            cleanHex.removeFirst()
        }
        
        var rgb: UInt64 = 0
        guard Scanner(string: cleanHex).scanHexInt64(&rgb) else { return .gray }
        
        let r, g, b, a: Double
        if cleanHex.count == 6 {
            r = Double((rgb >> 16) & 0xFF) / 255.0
            g = Double((rgb >> 8) & 0xFF) / 255.0
            b = Double(rgb & 0xFF) / 255.0
            a = 1.0
        } else if cleanHex.count == 8 {
            r = Double((rgb >> 24) & 0xFF) / 255.0
            g = Double((rgb >> 16) & 0xFF) / 255.0
            b = Double((rgb >> 8) & 0xFF) / 255.0
            a = Double(rgb & 0xFF) / 255.0
        } else {
            return .gray
        }
        
        return Color(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}
