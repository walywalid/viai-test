//
//  MetricCardView.swift
//  IJAI
//
//  Created by Samuel Boniface on 14/08/2025.
//

//
//  MetricCardView.swift
//  IJAI
//

import SwiftUI

struct MetricCardView: View {
    struct Icon: Hashable {
        let systemName: String
    }

    let title: String
    let icon: Icon
    let value: String
    let subtitle: String?
    let showsClose: Bool
    let onClose: (() -> Void)?

    init(
        title: String,
        icon: Icon,
        value: String,
        subtitle: String? = nil,
        showsClose: Bool = false,
        onClose: (() -> Void)? = nil
    ) {
        self.title = title
        self.icon = icon
        self.value = value
        self.subtitle = subtitle
        self.showsClose = showsClose
        self.onClose = onClose
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: icon.systemName)
                    .font(.title3.weight(.semibold))
                Text(title)
                    .font(VIAITheme.brandFont(.title3).monospaced())
                    .tracking(1.2)
                Spacer()
                if showsClose {
                    Button {
                        onClose?()
                    } label: {
                        Image(systemName: "xmark.circle")
                            .font(.title3.weight(.semibold))
                    }
                    .tint(VIAITheme.neon)
                }
            }

            HStack {
                Text(value)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Spacer()
                if let subtitle {
                    Text(subtitle)
                        .font(.headline.monospaced())
                        .foregroundStyle(VIAITheme.faint)
                }
            }
        }
        .padding(18)
        .background(VIAITheme.cardBG)
        .clipShape(RoundedRectangle(cornerRadius: VIAITheme.cornerRadius))
        .foregroundStyle(VIAITheme.neonText)
    }
}

#Preview {
    ZStack {
        VIAITheme.bg.ignoresSafeArea()
        VStack(spacing: 16) {
            MetricCardView(
                title: "Duration",
                icon: .init(systemName: "clock"),
                value: "00:00:00"
            )
            MetricCardView(
                title: "Distance",
                icon: .init(systemName: "mappin.and.ellipse"),
                value: "0",
                subtitle: "Km",
                showsClose: true
            )
        }
        .padding()
    }
}
