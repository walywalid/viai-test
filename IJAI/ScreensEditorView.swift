//
//  ScreensEditorView.swift
//  IJAI
//

import SwiftUI

/// Simple, local-editor model (self-contained).
/// Hook it to your AppModel if you want persistence.
struct ScreenSlot: Identifiable, Equatable {
    enum Kind: String, CaseIterable, Identifiable {
        case duration, distance, pace, power
        var id: String { rawValue }

        var title: String {
            switch self {
            case .duration: return "Duration"
            case .distance: return "Distance"
            case .pace:     return "Pace"
            case .power:    return "Power"
            }
        }
        var icon: String {
            switch self {
            case .duration: return "clock"
            case .distance: return "mappin.and.ellipse"
            case .pace:     return "gauge.with.dots.needle.33percent"
            case .power:    return "bolt"
            }
        }
        var unit: String? {
            switch self {
            case .duration: return nil
            case .distance: return "Km"
            case .pace:     return nil
            case .power:    return "%"
            }
        }
        var defaultValue: String {
            switch self {
            case .duration: return "0"
            case .distance: return "0"
            case .pace:     return "0"
            case .power:    return "0"
            }
        }
    }

    let id = UUID()
    var kind: Kind
}

struct ScreensEditorView: View {
    @Environment(\.dismiss) private var dismiss

    // 4 slots like in the screenshots (1 big, 1 big, 2 half)
    @State private var slots: [ScreenSlot?] = [
        .some(.init(kind: .duration)),
        .some(.init(kind: .distance)),
        .some(.init(kind: .pace)),
        .some(.init(kind: .power))
    ]

    // Identifiable wrapper so `.sheet(item:)` works
    private struct SheetKey: Identifiable { let id = UUID(); let index: Int }
    @State private var sheetKey: SheetKey? = nil

    var body: some View {
        ZStack {
            VIAITheme.bg.ignoresSafeArea()

            VStack(spacing: 22) {
                Text("Modify my screens")
                    .font(.largeTitle.monospaced().weight(.bold))
                    .foregroundStyle(VIAITheme.neon)
                    .padding(.top, 8)

                // Grid
                VStack(spacing: 14) {
                    // Row 1 — big card
                    cardRowBig(index: 0)
                    // Row 2 — big card
                    cardRowBig(index: 1)
                    // Row 3 — two half cards
                    HStack(spacing: 14) {
                        cardHalf(index: 2)
                        cardHalf(index: 3)
                    }
                }
                .padding(.horizontal)

                Spacer()

                Button("Validate changes") {
                    // TODO: persist to AppModel if you want (e.g., model.hudSlots = slots.map { $0?.kind })
                    dismiss()
                }
                .buttonStyle(VIAIButtonStyle())
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
        }
        .sheet(item: $sheetKey) { key in
            MetricPicker { newKind in
                withAnimation {
                    slots[key.index] = ScreenSlot(kind: newKind)
                }
            }
            .presentationDetents([.medium, .large])
            .presentationCornerRadius(24)
        }
    }

    // MARK: Cards

    @ViewBuilder
    private func cardRowBig(index: Int) -> some View {
        HStack(spacing: 14) {
            card(for: index)
            // Right-side “+” column from screenshots
            VStack {
                Spacer()
                addButton(index: index)
                Spacer()
            }
            .frame(width: 54)
            .background(VIAITheme.cardBG)
            .clipShape(RoundedRectangle(cornerRadius: VIAITheme.cornerRadius))
            .foregroundStyle(VIAITheme.neon)
        }
    }

    @ViewBuilder
    private func cardHalf(index: Int) -> some View {
        ZStack(alignment: .trailing) {
            card(for: index)
            // small “+” column
            VStack {
                Spacer()
                addButton(index: index)
                Spacer()
            }
            .frame(width: 54)
            .background(VIAITheme.cardBG)
            .clipShape(RoundedRectangle(cornerRadius: VIAITheme.cornerRadius))
            .foregroundStyle(VIAITheme.neon)
            .padding(.leading, 6)
        }
    }

    @ViewBuilder
    private func card(for index: Int) -> some View {
        if let slot = slots[index] {
            MetricCardView(
                title: slot.kind.title,
                icon: .init(systemName: slot.kind.icon),
                value: slot.kind.defaultValue,
                subtitle: slot.kind.unit,
                showsClose: true
            ) {
                withAnimation { slots[index] = nil }
            }
        } else {
            Button {
                sheetKey = SheetKey(index: index)
            } label: {
                HStack {
                    Image(systemName: "plus.circle")
                        .font(.title2.weight(.semibold))
                    Text("Add metric")
                        .font(.headline.monospaced())
                }
                .frame(maxWidth: .infinity)
                .padding(18)
                .foregroundStyle(VIAITheme.neon)
                .background(VIAITheme.cardBG)
                .clipShape(RoundedRectangle(cornerRadius: VIAITheme.cornerRadius))
            }
        }
    }

    private func addButton(index: Int) -> some View {
        Button {
            sheetKey = SheetKey(index: index)
        } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .frame(width: 24, height: 24)
        }
        .tint(VIAITheme.neon)
    }
}

// MARK: - Picker Sheet

private struct MetricPicker: View {
    var onPick: (ScreenSlot.Kind) -> Void

    var body: some View {
        ZStack {
            VIAITheme.bg.ignoresSafeArea()
            List {
                Section {
                    Text("Please select your unit of measurement")
                        .font(.headline.monospaced())
                        .foregroundStyle(VIAITheme.neon)
                        .listRowBackground(Color.clear)
                }

                ForEach(ScreenSlot.Kind.allCases) { kind in
                    Button {
                        onPick(kind)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: icon(for: kind))
                                .frame(width: 26)
                            Text(title(for: kind))
                            Spacer()
                        }
                        .foregroundStyle(VIAITheme.neon)
                    }
                    .listRowBackground(VIAITheme.cardBG)
                }
            }
            .scrollContentBackground(.hidden)
        }
    }

    private func icon(for k: ScreenSlot.Kind) -> String {
        switch k {
        case .duration: return "speedometer" // decorative
        case .distance: return "mappin"
        case .pace:     return "gauge"
        case .power:    return "bolt.fill"
        }
    }

    private func title(for k: ScreenSlot.Kind) -> String {
        switch k {
        case .duration: return "Duration"
        case .distance: return "Distance"
        case .pace:     return "Pace"
        case .power:    return "Power"
        }
    }
}
