//
//  VLensEngine.swift
//  IJAI
//
//  V-Lens style runtime: cycles screens on gesture and renders a tidy HUD.
//  Marked @MainActor so it can safely read AppModel’s @Published properties.
//

import Foundation
import Combine

@MainActor
final class VLensEngine {

    // MARK: - Screen model

    enum Role: String, Codable, CaseIterable { case workout, paceFocus, minimal }

    struct Screen: Identifiable, Codable {
        var id = UUID()
        var title: String
        var role: Role
        var brightness: Int
        var enabled: Bool
    }

    // Exposed (optional for UI)
    @Published private(set) var currentIndex: Int = 0
    @Published private(set) var screens: [Screen] = []

    // MARK: - Dependencies
    private weak var model: AppModel?
    private let display: ActiveLookService

    // MARK: - Runtime
    private var cancellables = Set<AnyCancellable>()
    private var tick: AnyCancellable?
    private var lastGestureSeen: Date?

    // MARK: - Init

    init(model: AppModel, display: ActiveLookService) {
        self.model = model
        self.display = display

        // Default deck
        self.screens = [
            Screen(title: "Performance", role: .workout,   brightness: 12, enabled: true),
            Screen(title: "Pace Focus",  role: .paceFocus, brightness: 12, enabled: true),
            Screen(title: "Minimal",     role: .minimal,   brightness: 11, enabled: true)
        ]

        // Gesture → next screen (ensure we receive on main)
        display.lastGestureAt
            .receive(on: RunLoop.main)
            .sink { [weak self] d in
                guard let self, let d else { return }
                if self.lastGestureSeen == nil || d > self.lastGestureSeen! {
                    self.lastGestureSeen = d
                    self.nextScreen()
                }
            }
            .store(in: &cancellables)

        start()
    }

    // Deinit is nonisolated; don't call main-actor methods from here.
    deinit {
        // Just cancel the timer; that’s safe and avoids the isolation violation.
        tick?.cancel()
    }

    // MARK: - Control

    func start() {
        stop()
        tick = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.renderNow()
            }
    }

    func stop() { tick?.cancel(); tick = nil }

    func nextScreen() {
        guard !screens.isEmpty else { return }
        var idx = currentIndex
        for _ in 0..<screens.count {
            idx = (idx + 1) % screens.count
            if screens[idx].enabled { currentIndex = idx; break }
        }
        renderNow()
    }

    func previousScreen() {
        guard !screens.isEmpty else { return }
        var idx = currentIndex
        for _ in 0..<screens.count {
            idx = (idx - 1 + screens.count) % screens.count
            if screens[idx].enabled { currentIndex = idx; break }
        }
        renderNow()
    }

    // MARK: - Rendering

    private func renderNow() {
        guard let model else { return }
        guard screens.indices.contains(currentIndex) else { return }
        let s = screens[currentIndex]

        let hr   = max(0, model.heartRate)
        let pace = model.paceMinPerKm
        let dist = model.distanceKm
        let t    = model.elapsed

        switch s.role {
        case .workout:
            display.sendWorkoutHUD(
                hr: hr,
                pace: pace,
                distKm: dist,
                elapsed: t,
                brightness: s.brightness
            )

        case .paceFocus:
            display.sendWorkoutHUD(
                hr: hr,
                pace: pace,
                distKm: dist,
                elapsed: t,
                brightness: max(1, min(15, s.brightness + 1))
            )

        case .minimal:
            let hrT   = "\(hr)"
            let paceT = paceString(pace)
            let distT = String(format: "%.2f", dist)
            let timeT = timeString(t)

            let cmds: [ALCommand] = [
                .init(kind: .clear),
                .init(kind: .luma(max(1, min(15, s.brightness)))),
                .init(kind: .text(x: 16, y: 28,  font: 3, opt: 15, str: "HR \(hrT)")),
                .init(kind: .text(x: 16, y: 64,  font: 2, opt: 15, str: "P \(paceT)")),
                .init(kind: .text(x: 16, y: 100, font: 2, opt: 15, str: "D \(distT)")),
                .init(kind: .text(x: 16, y: 136, font: 2, opt: 15, str: timeT))
            ]
            display.send(commands: cmds)
        }
    }

    // MARK: - Helpers

    private func paceString(_ paceMinPerKm: Double) -> String {
        guard paceMinPerKm > 0, paceMinPerKm.isFinite else { return "--:--" }
        let totalSec = Int((paceMinPerKm * 60).rounded())
        return String(format: "%d:%02d", totalSec / 60, totalSec % 60)
    }

    private func timeString(_ elapsed: TimeInterval) -> String {
        let s = Int(elapsed)
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec)
                     : String(format: "%02d:%02d", m, sec)
    }
}
