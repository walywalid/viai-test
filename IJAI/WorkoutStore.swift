import Foundation

struct WorkoutRecord: Codable, Identifiable {
    var id = UUID()
    var date: Date
    var duration: TimeInterval
    var distanceKm: Double
    var avgHR: Int?
    var notes: String?
}

final class WorkoutStore: ObservableObject {
    static let shared = WorkoutStore()

    @Published private(set) var records: [WorkoutRecord] = []

    // Persistence key
    fileprivate let key = "WorkoutStore.records"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let recs = try? JSONDecoder().decode([WorkoutRecord].self, from: data) {
            records = recs
        }
    }

    func add(_ rec: WorkoutRecord) {
        records.append(rec)
        persist()
    }

    func remove(at offsets: IndexSet) {
        records.remove(atOffsets: offsets)
        persist()
    }
    
    func updateWorkoutName(recordId: UUID, newName: String) {
        if let index = records.firstIndex(where: { $0.id == recordId }) {
            records[index].notes = newName
            persist()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
