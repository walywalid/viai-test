import Foundation
import HealthKit
import Combine

final class HealthService {
    static let shared = HealthService()

    // Public streams
    let heartRateBPM = CurrentValueSubject<Int?, Never>(nil)
    let distanceKm    = CurrentValueSubject<Double, Never>(0)
    let paceMinPerKm  = CurrentValueSubject<Double, Never>(0)
    let errors        = PassthroughSubject<String, Never>()

    @Published private(set) var isStreaming: Bool = false

    private let store = HKHealthStore()
    private var hrQuery: HKAnchoredObjectQuery?
    private var distQuery: HKAnchoredObjectQuery?
    private var hrAnchor: HKQueryAnchor?
    private var distAnchor: HKQueryAnchor?

    private var sessionStart: Date?
    private var lastSampleAt: Date?

    private var cumulativeMeters: Double = 0
    private var distHistory: [(t: Date, meters: Double)] = []
    private let paceWindowSeconds: TimeInterval = 20
    private let minDistanceStepMeters: Double = 8


    private var smoothedHR: Double?
    private let hrAlpha: Double = 0.35

    private init() {}

    // MARK: Authorization
    func requestAuthorizationIfNeeded() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let toRead: Set<HKObjectType> = [
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning)!,
            HKObjectType.workoutType()
        ]
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            store.requestAuthorization(toShare: [], read: toRead) { _, err in
                if let err { cont.resume(throwing: err) } else { cont.resume(returning: ()) }
            }
        }
    }

    // MARK: Session window
    func setSessionWindow(start: Date?) {
        sessionStart = start
        hrAnchor = nil; distAnchor = nil
        smoothedHR = nil
        cumulativeMeters = 0
        distHistory.removeAll()
        DispatchQueue.main.async {
            self.heartRateBPM.send(nil)
            self.distanceKm.send(0)
            self.paceMinPerKm.send(0)
        }
    }

    // MARK: Start/Stop
    func startStreams() {
        startHeartRateStream()
        startDistanceStream()
    }
    func stopStreams() {
        if let q = hrQuery { store.stop(q) }
        if let q = distQuery { store.stop(q) }
        hrQuery = nil; distQuery = nil
        isStreaming = false
    }

    // MARK: Heart Rate
    private func startHeartRateStream() {
        guard let type = HKObjectType.quantityType(forIdentifier: .heartRate) else { return }
        let pred = predicateForSession(type)
        let unit = HKUnit.count().unitDivided(by: .minute())
        let q = HKAnchoredObjectQuery(type: type, predicate: pred, anchor: hrAnchor, limit: HKObjectQueryNoLimit) { [weak self] _, s, _, a, e in
            guard let self else { return }
            self.hrAnchor = a
            if let e { self.emitError("HR query: \(e.localizedDescription)"); return }
            self.consumeHR(samples: s as? [HKQuantitySample] ?? [], unit: unit)
        }
        q.updateHandler = { [weak self] _, s, _, a, e in
            guard let self else { return }
            self.hrAnchor = a
            if let e { self.emitError("HR update: \(e.localizedDescription)"); return }
            self.consumeHR(samples: s as? [HKQuantitySample] ?? [], unit: unit)
        }
        store.execute(q); hrQuery = q
    }
    private func consumeHR(samples: [HKQuantitySample], unit: HKUnit) {
        guard let latest = samples.max(by: { $0.endDate < $1.endDate }) else { return }
        let bpm = latest.quantity.doubleValue(for: unit)
        lastSampleAt = Date(); isStreaming = true
        let smoothed: Double
        if let prev = smoothedHR { smoothed = prev * (1 - hrAlpha) + bpm * hrAlpha; smoothedHR = smoothed }
        else { smoothedHR = bpm; smoothed = bpm }
        DispatchQueue.main.async { self.heartRateBPM.send(Int(round(smoothed))) }
    }

    // MARK: Distance + Pace
    private func startDistanceStream() {
        guard let type = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) else { return }
        let pred = predicateForSession(type)
        let unit = HKUnit.meter()
        let q = HKAnchoredObjectQuery(type: type, predicate: pred, anchor: distAnchor, limit: HKObjectQueryNoLimit) { [weak self] _, s, _, a, e in
            guard let self else { return }
            self.distAnchor = a
            if let e { self.emitError("Distance query: \(e.localizedDescription)"); return }
            self.consumeDistance(samples: s as? [HKQuantitySample] ?? [], unit: unit)
        }
        q.updateHandler = { [weak self] _, s, _, a, e in
            guard let self else { return }
            self.distAnchor = a
            if let e { self.emitError("Distance update: \(e.localizedDescription)"); return }
            self.consumeDistance(samples: s as? [HKQuantitySample] ?? [], unit: unit)
        }
        store.execute(q); distQuery = q
    }
    private func consumeDistance(samples: [HKQuantitySample], unit: HKUnit) {
        let sorted = samples.sorted(by: { $0.endDate < $1.endDate })
        var added = 0.0
        for s in sorted { added += max(0, s.quantity.doubleValue(for: unit)) }
        guard added >= minDistanceStepMeters else { markStreamingIfFresh(); return }

        cumulativeMeters += added
        let now = Date()
        distHistory.append((now, cumulativeMeters))
        let cutoff = now.addingTimeInterval(-paceWindowSeconds)
        while let first = distHistory.first, first.t < cutoff { distHistory.removeFirst() }

        let km = cumulativeMeters / 1000.0
        var pace = 0.0
        if let first = distHistory.first, let last = distHistory.last, last.meters > first.meters {
            let dMeters = last.meters - first.meters
            let dSec = last.t.timeIntervalSince(first.t)
            if dMeters > 0, dSec > 0 { pace = (dSec / 60.0) / (dMeters / 1000.0) }
        }
        DispatchQueue.main.async {
            self.distanceKm.send(km)
            self.paceMinPerKm.send(pace.isFinite ? pace : 0)
        }
        markStreamingIfFresh()
    }


    // Helpers
    private func predicateForSession(_ type: HKSampleType) -> NSPredicate? {
        if let start = sessionStart {
            return HKQuery.predicateForSamples(withStart: start, end: nil, options: [.strictStartDate])
        }
        let from = Date().addingTimeInterval(-30*60)
        return HKQuery.predicateForSamples(withStart: from, end: nil, options: [])
    }
    private func markStreamingIfFresh() {
        if let t = lastSampleAt { isStreaming = Date().timeIntervalSince(t) < 5 } else { isStreaming = false }
    }
    private func emitError(_ msg: String) { DispatchQueue.main.async { self.errors.send(msg) } }
}
