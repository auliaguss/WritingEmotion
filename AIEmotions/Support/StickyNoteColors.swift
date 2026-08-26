//
//  NoteColors.swift
//  AIEmotions
//
//  Created by Gusti Sandyaga Putra Wardhana on 25/08/26.
//

import SwiftUI

let stickyNoteColors: [Color] = [
    Color.fromHex("#9BF6FF"), // Pastel Cyan
    Color.fromHex("#A0C4FF"), // Pastel Soft Blue
    Color.fromHex("#BDB2FF"), // Pastel Lavender / Purple
    Color.fromHex("#CAFFBF"), // Pastel Mint Green
    Color.fromHex("#FFADAD"), // Pastel Soft Red / Coral Pink
    Color.fromHex("#FFC6FF") // Pastel Bubblegum / Orchid Pink
    
    /// Unused
    /// Color.fromHex("#FDFFB6"), // Pastel Cream Yellow
    /// Color.fromHex("#FFD6A5") // Pastel Peach / Soft Orange
]

struct StickyNotePreviewView: View {
    let stickyNoteColors: [(hex: String, color: Color)] = [
        ("#9BF6FF", Color.fromHex("#9BF6FF")),
        ("#A0C4FF", Color.fromHex("#A0C4FF")),
        ("#BDB2FF", Color.fromHex("#BDB2FF")),
        ("#CAFFBF", Color.fromHex("#CAFFBF")),
        ("#FDFFB6", Color.fromHex("#FDFFB6")),
        ("#FFADAD", Color.fromHex("#FFADAD")),
        ("#FFC6FF", Color.fromHex("#FFC6FF")),
        ("#FFD6A5", Color.fromHex("#FFD6A5"))
    ]
    
    // 2-column grid layout
    let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(stickyNoteColors, id: \.hex) { item in
                    RoundedRectangle(cornerRadius: 16)
                        .fill(item.color)
                        .frame(height: 100)
                        .overlay(
                            Text(item.hex)
                                .font(.system(.subheadline, design: .monospaced))
                                .fontWeight(.bold)
                                .foregroundColor(.black.opacity(0.6))
                        )
                        .shadow(color: .black.opacity(0.08), radius: 4, x: 0, y: 2)
                }
            }
            .padding()
        }
        .background(Color.fromHex("#F5F2E8")) // Uses your card/bg color
    }
}

#Preview {
    StickyNotePreviewView()
}
