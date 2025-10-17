import SwiftUI

struct HistoryView: View {
    // Observe the shared store so the list refreshes on changes
    @ObservedObject private var store = WorkoutStore.shared

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.records) { rec in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(rec.date, style: .date)
                            Text(rec.date, style: .time)
                        }
                        .font(.subheadline).bold()

                        HStack(spacing: 12) {
                            Text(String(format: "%.2f km", rec.distanceKm))
                            if let hr = rec.avgHR { Text("\(hr) bpm") }
                            Text(timeString(rec.duration))
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)

                        if let notes = rec.notes, !notes.isEmpty {
                            Text(notes).font(.footnote)
                        }
                    }
                    .padding(.vertical, 4)
                }
                // IMPORTANT: pass a FUNCTION (not a binding) to onDelete
                .onDelete { indexSet in
                    store.remove(at: indexSet)
                }
            }
            .navigationTitle("History")
            .toolbar { EditButton() }
        }
    }

    private func timeString(_ t: TimeInterval) -> String {
        let s = Int(t), h = s/3600, m = (s%3600)/60, sec = s%60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec)
                     : String(format: "%02d:%02d", m, sec)
    }
}
