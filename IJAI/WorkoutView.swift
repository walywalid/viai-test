import SwiftUI
import MapKit

struct WorkoutView: View {
    @EnvironmentObject var model: AppModel

    private func paceString(_ pace: Double) -> String {
        guard pace > 0, pace.isFinite else { return "--:-- /km" }
        let s = Int((pace * 60).rounded())
        return String(format: "%d:%02d /km", s/60, s%60)
    }

    private func timeString(_ t: TimeInterval) -> String {
        let s = Int(t), h = s/3600, m = (s%3600)/60, sec = s%60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec)
                     : String(format: "%02d:%02d", m, sec)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {

                    // --- Interactive Map Pane ---
                    WorkoutMapView()
                        .frame(height: 320)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .shadow(radius: 2)

                    // --- Quick tips for map interaction ---
                    Text("Tip: Long-press on the map to set destination. The map follows you and draws your workout route.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)

                    // --- Live metrics tiles ---
                    HStack {
                        Metric(title: "HR", value: "\(model.heartRate)", unit: "bpm")
                        Metric(title: "Pace", value: paceString(model.paceMinPerKm))
                    }

                    Metric(title: "Distance", value: String(format: "%.2f", model.distanceKm), unit: "km")

                    Metric(title: "Elapsed", value: timeString(model.elapsed))

                    // --- Controls ---
                    VStack(spacing: 12) {
                        WorkoutControlButtons()
                        
                        Text("HUD Status: \(model.isConnectedToGlasses ? "Connected" : "Disconnected")")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    if let e = model.lastError {
                        Text(e).font(.footnote).foregroundStyle(.red)
                    }
                }
                .padding()
            }
            .navigationTitle("Workout")
        }
    }
}

private struct Metric: View {
    let title: String
    let value: String
    var unit: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.title3).monospaced()
                if let unit { Text(unit).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

private struct WorkoutControlButtons: View {
    @EnvironmentObject var model: AppModel
    
    var body: some View {
        VStack(spacing: 12) {
            if !model.isWorkoutRunning {
                // Start button when workout is not running
                Button(action: {
                    model.startWorkout()
                }) {
                    if model.isCountingDown {
                        Label("Starting...", systemImage: "clock.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                    } else {
                        Label("Start Workout", systemImage: "play.circle.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                }
                .background(model.isCountingDown ? Color.gray : Color.green)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .disabled(!model.isConnectedToGlasses || model.isCountingDown)
            } else {
                // Stop and Pause buttons when workout is running
                HStack(spacing: 8) {
                    // Stop button (red)
                    Button(action: {
                        model.stopWorkout()
                    }) {
                        Label("Stop", systemImage: "stop.circle.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .background(Color.red)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    
                    // Pause/Resume button (orange)
                    Button(action: {
                        if model.isWorkoutPaused {
                            model.resumeWorkout()
                        } else {
                            model.pauseWorkout()
                        }
                    }) {
                        Label(model.isWorkoutPaused ? "Resume" : "Pause", 
                              systemImage: model.isWorkoutPaused ? "playpause.circle.fill" : "pause.circle.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .background(Color.orange)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }
}

