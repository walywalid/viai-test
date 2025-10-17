//
//  GlassesView.swift
//  IJAI
//

import SwiftUI

struct GlassesView: View {
    @EnvironmentObject var model: AppModel
    @State private var isGlassesExpanded = false
    @State private var isRingsExpanded = false

    // Int (1…15) <-> Double for Slider
    private var brightnessBinding: Binding<Double> {
        Binding<Double>(
            get: { Double(model.brightness) },
            set: { newVal in
                model.brightness = Int(newVal.rounded())
                model.applyBrightness()
            }
        )
    }

    var body: some View {
        NavigationView {
            List {

                // ---------- GLASSES ----------
                DisclosureGroup(
                    isExpanded: $isGlassesExpanded,
                    content: {
                        VStack(alignment: .leading, spacing: 12) {
                            // Connection Controls
                            HStack(spacing: 10) {
                                Circle()
                                    .frame(width: 10, height: 10)
                                    .foregroundColor(model.isConnectedToGlasses ? .green : .gray)
                                if model.isConnectedToGlasses {
                                    Text("Connected")
                                } else {
                                    Text("Disconnected")
                                }
                                Spacer()
                                if model.isConnectedToGlasses {
                                    Button("Disconnect") { model.disconnectGlasses() }
                                        .buttonStyle(.bordered)
                                } else {
                                    Button("Connect") { model.connectGlasses(named: model.discoveredGlasses.first) }
                                        .buttonStyle(.borderedProminent)
                                }
                            }
                            
                            // Brightness Control (only when connected)
                            if model.isConnectedToGlasses {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Brightness").font(.subheadline)
                                    HStack {
                                        Image(systemName: "sun.min")
                                        Slider(value: brightnessBinding, in: 1...15, step: 1)
                                        Image(systemName: "sun.max")
                                    }
                                    Text("Current: \(model.brightness)")
                                        .font(.footnote).foregroundColor(.secondary)
                                }
                                
                            }
                        }
                        .padding(.vertical, 8)
                    },
                    label: {
                        HStack {
                            Image(systemName: "eyeglasses")
                                .foregroundColor(.blue)
                            Text("Smart Glasses")
                                .font(.headline)
                            Spacer()
                            Circle()
                                .frame(width: 8, height: 8)
                                .foregroundColor(model.isConnectedToGlasses ? .green : .gray)
                        }
                    }
                )

                // ---------- RINGS ----------
                DisclosureGroup(
                    isExpanded: $isRingsExpanded,
                    content: {
                        VStack(alignment: .leading, spacing: 12) {
                            // Connection Status
                            HStack(spacing: 10) {
                                Circle()
                                    .frame(width: 10, height: 10)
                                    .foregroundColor(model.isConnectedToRing ? .green : .gray)
                                if model.isConnectedToRing {
                                    Text("Connected")
                                    if let name = model.connectedRingName {
                                        Text("(\(name))").foregroundColor(.secondary)
                                    }
                                } else {
                                    Text("Disconnected")
                                }
                                Spacer()
                                if model.isConnectedToRing {
                                    Button("Disconnect") { model.stopRing() }
                                        .buttonStyle(.bordered)
                                } else {
                                    Button("Connect") { model.startRing() }
                                        .buttonStyle(.borderedProminent)
                                }
                            }
                            
                            // Health Metrics
                            if model.isConnectedToRing {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Health Metrics").font(.subheadline)
                                    
                                    if let hr = model.lastRingHRAverage {
                                        HStack {
                                            Image(systemName: "heart.fill")
                                                .foregroundColor(.red)
                                            Text("Heart Rate: \(hr) bpm")
                                        }
                                    }
                                    
                                    if let spo2 = model.lastRingSpO2Average {
                                        HStack {
                                            Image(systemName: "lungs.fill")
                                                .foregroundColor(.blue)
                                            Text("SpO₂: \(spo2)%")
                                        }
                                    }
                                    
                                    if let hrv = model.lastRingHRVAverage {
                                        HStack {
                                            Image(systemName: "waveform.path.ecg")
                                                .foregroundColor(.green)
                                            Text("HRV: \(hrv)")
                                        }
                                    }
                                }
                            }
                            
                        }
                        .padding(.vertical, 8)
                    },
                    label: {
                        HStack {
                            Image(systemName: "circle.dotted")
                                .foregroundColor(.purple)
                            Text("Smart Rings")
                                .font(.headline)
                            Spacer()
                            Circle()
                                .frame(width: 8, height: 8)
                                .foregroundColor(model.isConnectedToRing ? .green : .gray)
                        }
                    }
                )


            }
            .listStyle(InsetGroupedListStyle())
            .navigationBarTitle("Devices")
        }
    }
}

#if DEBUG
struct GlassesView_Previews: PreviewProvider {
    static var previews: some View {
        GlassesView().environmentObject(AppModel())
    }
}
#endif

