//
//  LocationService.swift
//  IJAI
//

import Foundation
import CoreLocation
import Combine

@MainActor
final class LocationService: NSObject, CLLocationManagerDelegate {

    static let shared = LocationService()

    private let manager = CLLocationManager()

    // Raw stream
    private let subject = PassthroughSubject<CLLocation, Never>()
    var locationStream: AnyPublisher<CLLocation, Never> { subject.eraseToAnyPublisher() }

    // Derived metrics
    let distanceKm = CurrentValueSubject<Double, Never>(0)
    let paceMinPerKm = CurrentValueSubject<Double, Never>(0)
    let errors = PassthroughSubject<String, Never>()

    // Internals
    private var lastGood: CLLocation?
    private var totalMeters: Double = 0

    // Pace smoothing (EMA)
    private var smoothedPace: Double?
    private let paceAlpha: Double = 0.25

    // Filters
    private let maxAgeSec: TimeInterval = 5
    private let maxHAcc: CLLocationAccuracy = 25      // meters
    private let minStepMeters: Double = 2.5           // reject jitter
    private let minSpeed: CLLocationSpeed = 0.3       // m/s to consider moving

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .fitness
        manager.distanceFilter = 3
        // If you want better tracking while screen is locked:
        // manager.allowsBackgroundLocationUpdates = true
    }

    func requestAuthorizationIfNeeded() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        default: break
        }
    }

    func start() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        totalMeters = 0
        smoothedPace = nil
        lastGood = nil
        distanceKm.send(0)
        paceMinPerKm.send(0)
        manager.startUpdatingLocation()
    }

    func stop() {
        manager.stopUpdatingLocation()
        lastGood = nil
        totalMeters = 0
        smoothedPace = nil
        distanceKm.send(0)
        paceMinPerKm.send(0)
    }

    // MARK: Delegate

    nonisolated func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        Task { @MainActor in
            if status == .authorizedAlways || status == .authorizedWhenInUse {
                self.manager.startUpdatingLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in self.ingest(loc) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.errors.send("Location error: \(error.localizedDescription)") }
    }

    // MARK: Processing

    private func ingest(_ loc: CLLocation) {
        // Fresh & accurate?
        guard loc.timestamp.timeIntervalSinceNow > -maxAgeSec,
              loc.horizontalAccuracy > 0,
              loc.horizontalAccuracy <= maxHAcc else { return }

        subject.send(loc)

        if let prev = lastGood {
            let step = loc.distance(from: prev)
            guard step >= minStepMeters else { lastGood = loc; return }

            totalMeters += step
            distanceKm.send(totalMeters / 1000.0)

            // Prefer GPS speed when available, else windowed pace from distance/time
            var pace: Double = 0
            if loc.speed.isFinite, loc.speed >= minSpeed {
                // pace [min/km] = 1000 / (60 * speed[m/s])
                pace = 1000.0 / (60.0 * loc.speed)
            } else {
                let dt = loc.timestamp.timeIntervalSince(prev.timestamp)
                if dt > 0 {
                    let v = step / dt
                    if v >= minSpeed {
                        pace = 1000.0 / (60.0 * v)
                    }
                }
            }

            if pace > 0, pace.isFinite {
                if let s = smoothedPace {
                    smoothedPace = s * (1 - paceAlpha) + pace * paceAlpha
                } else {
                    smoothedPace = pace
                }
                paceMinPerKm.send(smoothedPace ?? pace)
            }
        }

        lastGood = loc
    }
}
