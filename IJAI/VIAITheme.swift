//
//  VIAITheme.swift
//  IJAI
//
//  Created by Samuel Boniface on 14/08/2025.
//
//
//  VIAITheme.swift
//  IJAI
//

import SwiftUI

// MARK: - Brand Colors + Common Styles

enum VIAITheme {
    // Approximates the neon yellow from your screenshots
    static let neon: Color = Color(red: 0.95, green: 1.00, blue: 0.20)
    static let neonText: Color = neon
    static let bg: Color = Color(.sRGB, red: 0.07, green: 0.08, blue: 0.08, opacity: 1.0)
    static let cardBG: Color = Color(.sRGB, red: 0.08, green: 0.09, blue: 0.09, opacity: 1.0)
    static let faint: Color = Color.white.opacity(0.6)

    static let cornerRadius: CGFloat = 14

    static func brandFont(_ style: Font) -> Font {
        // In case you later plug a custom font, keep all titles in one place
        style
    }
}

// MARK: - Brand Button (rounded pill)

struct VIAIButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(.black)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(VIAITheme.neon)
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1.0)
            .scaleEffect(configuration.isPressed ? 0.99 : 1.0)
    }
}

