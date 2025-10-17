//
//  HUDLayoutCalibratorView.swift
//  IJAI
//

import SwiftUI

struct HUDLayoutCalibratorView: View {
    @EnvironmentObject var model: AppModel
    @State private var newPresetName: String = ""

    private func push() { model.pushCurrentScreenToGlasses() }

    // Bind the whole structs so every change pushes + persists
    private var layoutBinding: Binding<HUDLayout> {
        Binding(get: { model.hudLayout },
                set: { model.hudLayout = $0; push() })
    }
    private var configBinding: Binding<HUDViewConfig> {
        Binding(get: { model.hudConfig },
                set: { model.hudConfig = $0; push() })
    }

    var body: some View {
        NavigationView {
            List {

                // ---------- CUSTOM VIEW ----------
                Text("Custom View (Fields)").font(.headline).textCase(nil)
                Toggle("Show Elapsed Time", isOn: configBinding.showElapsed)
                Toggle("Show Pace",          isOn: configBinding.showPace)
                Toggle("Show Heart Rate",    isOn: configBinding.showHR)
                Toggle("Show Distance",      isOn: configBinding.showDistance)

                // ---------- LAYOUT ----------
                Text("Layout (Positions & Fonts)").font(.headline).textCase(nil)

                // Canvas + alignment
                Stepper("Canvas Width: \(model.hudLayout.canvasWidth)",
                        value: layoutBinding.canvasWidth, in: 260...340, step: 1)
                Stepper("Left X: \(model.hudLayout.leftX)",
                        value: layoutBinding.leftX, in: 0...200, step: 1)
                Stepper("Right Padding: \(model.hudLayout.rightPadding)",
                        value: layoutBinding.rightPadding, in: 0...60, step: 1)

                // Rows (Y) — bump max if you need more vertical room
                let maxY = 200
                Stepper("Top Y (Time): \(model.hudLayout.topY)",
                        value: layoutBinding.topY, in: 0...maxY, step: 1)
                Stepper("Mid Y (Pace/HR): \(model.hudLayout.midY)",
                        value: layoutBinding.midY, in: 0...maxY, step: 1)
                Stepper("Bottom Y (Distance): \(model.hudLayout.botY)",
                        value: layoutBinding.botY, in: 0...maxY, step: 1)

                // Fonts
                Picker("Top Font", selection: layoutBinding.fontTop) {
                    ForEach(1...4, id: \.self) { Text("Font \($0)").tag($0) }
                }
                Picker("Mid Font", selection: layoutBinding.fontMid) {
                    ForEach(1...4, id: \.self) { Text("Font \($0)").tag($0) }
                }
                Picker("Bottom Font", selection: layoutBinding.fontBot) {
                    ForEach(1...4, id: \.self) { Text("Font \($0)").tag($0) }
                }

                // Right-align widths
                Text("Right Align Widths").font(.headline).textCase(nil)
                Stepper("Char W (Font 1): \(model.hudLayout.charWidthFont1)",
                        value: layoutBinding.charWidthFont1, in: 6...16, step: 1)
                Stepper("Char W (Font 2): \(model.hudLayout.charWidthFont2)",
                        value: layoutBinding.charWidthFont2, in: 6...16, step: 1)
                Stepper("Char W (Font 3): \(model.hudLayout.charWidthFont3)",
                        value: layoutBinding.charWidthFont3, in: 6...18, step: 1)

                // ---------- RENDERING & RATE ----------
                Text("Rendering & Rate").font(.headline).textCase(nil)
                Toggle("High Contrast Draw", isOn: Binding(get: { model.highContrast },
                                                           set: { model.highContrast = $0; push() }))
                Toggle("Clear Each Frame (less ghosting)", isOn: layoutBinding.clearEachFrame)

                HStack {
                    Image(systemName: "sun.min")
                    Slider(
                        value: Binding(get: { Double(model.brightness) },
                                       set: { model.brightness = Int($0.rounded()); model.applyBrightness(); push() }),
                        in: 1...15, step: 1
                    )
                    Image(systemName: "sun.max")
                }
                Text("Brightness: \(model.brightness)")
                    .font(.footnote).foregroundStyle(.secondary)

                // HUD refresh interval (persisted)
                Text("HUD Refresh Interval").font(.subheadline)
                HStack {
                    Slider(
                        value: Binding(get: { model.hudRefreshInterval },
                                       set: { model.hudRefreshInterval = $0 }),
                        in: 0.3...2.0, step: 0.1
                    )
                    Text(String(format: "%.1f s", model.hudRefreshInterval))
                        .font(.caption).foregroundStyle(.secondary)
                }

                HStack {
                    Button("Push HUD Now") { push() }
                        .buttonStyle(.borderedProminent)
                    Button("Reset Layout") {
                        model.resetHUDLayout(); push()
                    }.buttonStyle(.bordered)
                    Button("Reset Fields") {
                        model.resetHUDConfig(); push()
                    }.buttonStyle(.bordered)
                }

                // ---------- PRESETS ----------
                Text("Presets").font(.headline).textCase(nil)

                VStack(alignment: .leading, spacing: 8) {
                    TextField("Preset name (e.g. 'Cycling Day', 'Night Run')", text: $newPresetName)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        Button("Save as New") {
                            model.savePresetAsNew(named: newPresetName)
                            newPresetName = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(newPresetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        if let first = model.hudPresets.first {
                            Button("Update First") { model.updatePreset(id: first.id) }
                                .buttonStyle(.bordered)
                        }
                    }
                }

                if model.hudPresets.isEmpty {
                    Text("No presets saved yet. Enter a name above and tap “Save as New”.")
                        .font(.footnote).foregroundColor(.secondary)
                } else {
                    ForEach(model.hudPresets) { p in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(p.name).font(.subheadline)
                            HStack {
                                Button("Apply")  { model.applyPreset(p) }
                                    .buttonStyle(.borderedProminent)
                                Button("Update") { model.updatePreset(id: p.id) }
                                    .buttonStyle(.bordered)
                                Button("Delete") { model.deletePreset(id: p.id) }
                                    .buttonStyle(.bordered).tint(.red)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Text("Tip: If the right column is slightly off, tweak Canvas Width, Right Padding, or the Char W values matching the font used.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .listStyle(InsetGroupedListStyle())
            .navigationBarTitle("HUD Calibrator")
        }
    }
}
