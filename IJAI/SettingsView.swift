//
//  SettingsView.swift
//  IJAI
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var model: AppModel

    // Int (1…15) <-> Double for Slider
    private var brightnessBinding: Binding<Double> {
        Binding<Double>(
            get: { Double(model.brightness) },
            set: { newVal in
                model.brightness = Int(newVal.rounded())
                model.applyBrightness()
                // Optional: also push to glasses if connected
                model.pushCurrentScreenToGlasses()
            }
        )
    }

    var body: some View {
        NavigationView {
            List {
                // ---------- WORKOUT ----------
                Text("Workout")
                    .font(.headline)
                    .textCase(nil)

                Toggle("Prefer GPS distance/pace", isOn: $model.preferGPSDistance)
                Toggle("High-contrast HUD draw", isOn: $model.highContrast)
                Toggle("Simulate data", isOn: $model.simulateData)

                // ---------- HUD ----------
                Text("HUD")
                    .font(.headline)
                    .textCase(nil)

                NavigationLink("HUD Layout Calibrator") {
                    HUDLayoutCalibratorView()
                        .environmentObject(model)
                }

                Button("Reset HUD Layout") {
                    model.resetHUDLayout()
                    model.pushCurrentScreenToGlasses()
                }
                .tint(.red)

                // ---------- DISPLAY ----------
                Text("Display")
                    .font(.headline)
                    .textCase(nil)

                HStack {
                    Image(systemName: "sun.min")
                    Slider(value: brightnessBinding, in: 1...15, step: 1)
                    Image(systemName: "sun.max")
                }
                Text("Current brightness: \(model.brightness)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                // ---------- DEBUG ----------
                Text("Debug")
                    .font(.headline)
                    .textCase(nil)

                Button("Clear Logs") {
                    model.debugLines.removeAll()
                }

                if let err = model.lastError {
                    Text(err)
                        .foregroundStyle(.red)
                        .font(.footnote)
                }
            }
            .listStyle(InsetGroupedListStyle())
            .navigationBarTitle("Settings")
        }
    }
}

#if DEBUG
struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
            .environmentObject(AppModel())
    }
}
#endif
