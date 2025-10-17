import SwiftUI

struct CalibrationView: View {
    // Use the module-qualified type to avoid ambiguity
    @EnvironmentObject var model: VIAI.AppModel

    var body: some View {
        Form {
            Section {
                HStack {
                    Button("⬅︎") { model.calibrationNudge(dx: -1, dy: 0) }
                    Button("➡︎") { model.calibrationNudge(dx:  1, dy: 0) }
                    Button("⬆︎") { model.calibrationNudge(dx:  0, dy: -1) }
                    Button("⬇︎") { model.calibrationNudge(dx:  0, dy: 1) }
                    Spacer()
                    Button("Reset") { model.calibrationReset() }
                        .foregroundStyle(.red)
                }
                .buttonStyle(.bordered)

                let (x, y) = model.calibrationGet()
                Text("Shift: x \(x)  y \(y)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Calibration")
            }
        }
        .navigationTitle("Calibrate")
    }
}
