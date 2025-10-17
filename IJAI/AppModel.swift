//
//  AppModel.swift
//  IJAI
//

import SwiftUI
import Combine
import Foundation
import CoreLocation
import CoreMotion

// MARK: - HUD Layout (persisted)

struct HUDLayout: Codable, Equatable {
    var canvasWidth: Int = 304
    var leftX: Int = 12
    var rightPadding: Int = 10
    var topY: Int = 8
    var midY: Int = 32
    var botY: Int = 56
    var fontTop: Int = 3
    var fontMid: Int = 3
    var fontBot: Int = 4
    var colorHigh: Int = 15
    var colorLow: Int = 12
    var charWidthFont1: Int = 8
    var charWidthFont2: Int = 10
    var charWidthFont3: Int = 12
    var clearEachFrame: Bool = true
    
    // Individual element positioning - Centered at X: 152, Y: 128
    var hrX: Int = 152 // Centered position
    var hrY: Int = 128 // Centered position
    var paceX: Int = 152 // Centered position
    var paceY: Int = 128 // Centered position
    var distX: Int = 152 // Centered position
    var distY: Int = 128 // Centered position
    var timeX: Int = 152 // Centered position
    var timeY: Int = 128 // Centered position
}

struct HUDViewConfig: Codable, Equatable {
    var showElapsed: Bool = false
    var showPace: Bool = false
    var showHR: Bool = false
    var showDistance: Bool = false
}

struct HUDPreset: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var layout: HUDLayout
    var config: HUDViewConfig
}

@MainActor
final class AppModel: ObservableObject {

    // MARK: - Connection / Devices
    @Published var isConnectedToGlasses: Bool = false
    @Published var connectedGlassesName: String? = nil
    @Published var discoveredGlasses: [String] = []

    // Ring status
    @Published var isConnectedToRing: Bool = false
    @Published var connectedRingName: String? = nil
    @Published var lastRingHRAverage: Int? = nil
    @Published var lastRingSpO2Average: Int? = nil
    @Published var lastRingHRVAverage: Int? = nil

    // MARK: - Live metrics (UI)
    @Published var isWorkoutRunning: Bool = false
    @Published var isWorkoutPaused: Bool = false
    @Published var heartRate: Int = 0
    @Published var paceMinPerKm: Double = 0.0
    @Published var distanceKm: Double = 0.0
    @Published var elapsed: TimeInterval = 0.0

    // Freshness / diagnostics
    @Published var lastHRAt: Date? = nil
    @Published var lastGPSAt: Date? = nil
    @Published var hrSampleCount: Int = 0
    @Published var gpsSampleCount: Int = 0

    // UI / settings
    @Published var lastError: String? = nil
    @Published var simulateData: Bool = false
    @Published var brightness: Int = 12
    @Published var highContrast: Bool = true
    @Published var sdkStatus: String = "Idle"
    @Published var debugLines: [String] = []

    // Telemetry (status strip)
    @Published var batteryPercent: Int? = nil
    @Published var flowStateText: String = "—"
    @Published var lastGestureAtDate: Date? = nil

    @Published var preferGPSDistance: Bool = true

    // HUD persisted
    @Published var hudLayout: HUDLayout = .init()        { didSet { persistHUDLayout() } }
    @Published var hudConfig: HUDViewConfig = .init()    { didSet { persistHUDConfig() } }

    @Published var hudPresets: [HUDPreset] = []          { didSet { persistHUDPresets() } }

    @Published var hudRefreshInterval: Double = 1.0 {
        didSet {
            persistHUDRefresh()
            if hudTimer != nil { startHUDTimer() }
        }
    }

    // MARK: - Services
    private let activeLook = ActiveLookService()
    private let health = HealthService.shared
    private let bleHR = BLEHeartRateService.shared
    private let location = LocationService.shared
    private let colmi = ColmiGlassesService()


    // Workout history
    private let workouts = WorkoutStore.shared
    private var workoutStartDate: Date?
    private var hrSum: Int = 0
    private var hrSamples: Int = 0

    // Timers / Combine
    private var tick: AnyCancellable?
    private var hudTimer: AnyCancellable?
    private var cancellables = Set<AnyCancellable>()

    // Persistence keys
    private let hudLayoutKey  = "HUDLayout.v1"
    private let hudConfigKey  = "HUDViewConfig.v1"
    private let hudPresetsKey = "HUDPresets.v1"
    private let hudRefreshKey = "HUDRefreshInterval.v1"

    // MARK: - Init
    init() {
        loadHUDLayout()
        loadHUDConfig()
        loadHUDPresets()
        loadHUDRefresh()

        // ActiveLook
        activeLook.isConnected
            .receive(on: RunLoop.main)
            .assign(to: &$isConnectedToGlasses)

        activeLook.discoveredNames
            .receive(on: RunLoop.main)
            .assign(to: &$discoveredGlasses)

        activeLook.logs
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.debugLines = $0 }
            .store(in: &cancellables)

        activeLook.batteryLevel
            .receive(on: RunLoop.main)
            .assign(to: &$batteryPercent)

        #if canImport(ActiveLookSDK)
        activeLook.flowState
            .map { state -> String in
                guard let s = state else { return "—" }
                switch s {
                case .on: return "Flow: ON"
                case .off: return "Flow: OFF"
                case .error: return "Flow: ERROR"
                case .overflow: return "Flow: OVERFLOW"
                case .unexpectedDataType: return "Flow: BAD-DATA"
                case .missingConfiguration: return "Flow: MISSING-CONFIG"
                @unknown default: return "Flow: ?"
                }
            }
            .receive(on: RunLoop.main)
            .assign(to: &$flowStateText)
        #endif

        activeLook.lastGestureAt
            .receive(on: RunLoop.main)
            .assign(to: &$lastGestureAtDate)

        // BLE HR (use only if ring HR is stale >2s)
        bleHR.heartRateBPM
            .receive(on: RunLoop.main)
            .sink { [weak self] bpm in
                guard let self, let bpm else { return }
                if self.lastHRAt == nil || Date().timeIntervalSince(self.lastHRAt!) > 2.0 {
                    self.heartRate = bpm
                    self.lastHRAt = Date()
                    self.hrSampleCount += 1
                }
            }
            .store(in: &cancellables)

        // HealthKit HR (fallback if both stale)
        health.heartRateBPM
            .receive(on: RunLoop.main)
            .sink { [weak self] bpm in
                guard let self, let bpm else { return }
                if self.simulateData { return }
                if self.lastHRAt == nil || Date().timeIntervalSince(self.lastHRAt!) > 2.0 {
                    self.heartRate = bpm
                    self.lastHRAt = Date()
                    self.hrSampleCount += 1
                }
            }
            .store(in: &cancellables)

        // GPS-first distance/pace
        location.distanceKm
            .receive(on: RunLoop.main)
            .sink { [weak self] km in
                guard let self else { return }
                if self.isWorkoutRunning && !self.simulateData && self.preferGPSDistance {
                    self.distanceKm = km
                    self.lastGPSAt = Date()
                    self.gpsSampleCount += 1
                }
            }
            .store(in: &cancellables)

        location.paceMinPerKm
            .receive(on: RunLoop.main)
            .sink { [weak self] pace in
                guard let self else { return }
                if self.isWorkoutRunning && !self.simulateData && self.preferGPSDistance && pace > 0 {
                    self.paceMinPerKm = pace
                    self.lastGPSAt = Date()
                }
            }
            .store(in: &cancellables)

        // HealthKit fallback distance/pace
        health.distanceKm
            .receive(on: RunLoop.main)
            .sink { [weak self] km in
                guard let self else { return }
                if self.isWorkoutRunning && !self.simulateData && !self.preferGPSDistance {
                    self.distanceKm = km
                    self.lastGPSAt = Date()
                    self.gpsSampleCount += 1
                }
            }
            .store(in: &cancellables)

        health.paceMinPerKm
            .receive(on: RunLoop.main)
            .sink { [weak self] pace in
                guard let self else { return }
                if self.isWorkoutRunning && !self.simulateData && !self.preferGPSDistance && pace > 0 {
                    self.paceMinPerKm = pace
                    self.lastGPSAt = Date()
                }
            }
            .store(in: &cancellables)

        health.errors
            .receive(on: RunLoop.main)
            .sink { [weak self] msg in self?.lastError = msg }
            .store(in: &cancellables)

        // --- Colmi integration ---
        colmi.setScanNamePrefix("R02")
        // 30s per metric, 30s pause between full cycles, and larger sample cap
        colmi.cyclePause = 30.0
        colmi.perMetricCollectSeconds = 30.0
        colmi.perMetricMaxSamples = 60
        colmi.scanTimeout = 5.0

        colmi.isConnected
            .receive(on: RunLoop.main)
            .assign(to: &$isConnectedToRing)

        colmi.deviceName
            .receive(on: RunLoop.main)
            .assign(to: &$connectedRingName)

        // Colmi HR has the highest precedence and sets HR immediately.
        colmi.hrAvg
            .receive(on: RunLoop.main)
            .sink { [weak self] v in
                guard let self, let v else { return }
                self.lastRingHRAverage = v
                self.heartRate = v
                self.lastHRAt = Date()
                self.hrSampleCount += 1
            }
            .store(in: &cancellables)

        colmi.spo2Avg
            .receive(on: RunLoop.main)
            .sink { [weak self] v in self?.lastRingSpO2Average = v }
            .store(in: &cancellables)

        colmi.hrvAvg
            .receive(on: RunLoop.main)
            .sink { [weak self] v in self?.lastRingHRVAverage = v }
            .store(in: &cancellables)

        // Surface Colmi logs into debugLines (append)
        colmi.logs
            .receive(on: RunLoop.main)
            .sink { [weak self] lines in
                guard let self else { return }
                var merged = self.debugLines
                for line in lines.suffix(10) {
                    if !merged.contains(line) { merged.append(line) }
                }
                if merged.count > 300 { merged.removeFirst(merged.count - 300) }
                self.debugLines = merged
            }
            .store(in: &cancellables)
    }

    // MARK: - Public Ring controls

    func startRing() { colmi.start() }
    func stopRing()  { colmi.stop() }
    func setRingScanPrefix(_ prefix: String) { colmi.setScanNamePrefix(prefix) }

    // MARK: - Persistence

    private func persistHUDLayout() {
        if let data = try? JSONEncoder().encode(hudLayout) {
            UserDefaults.standard.set(data, forKey: hudLayoutKey)
        }
    }
    private func loadHUDLayout() {
        guard let data = UserDefaults.standard.data(forKey: hudLayoutKey),
              let saved = try? JSONDecoder().decode(HUDLayout.self, from: data) else { return }
        hudLayout = saved
    }

    private func persistHUDConfig() {
        if let data = try? JSONEncoder().encode(hudConfig) {
            UserDefaults.standard.set(data, forKey: hudConfigKey)
        }
    }
    private func loadHUDConfig() {
        guard let data = UserDefaults.standard.data(forKey: hudConfigKey),
              let saved = try? JSONDecoder().decode(HUDViewConfig.self, from: data) else { return }
        hudConfig = saved
    }

    private func persistHUDPresets() {
        if let data = try? JSONEncoder().encode(hudPresets) {
            UserDefaults.standard.set(data, forKey: hudPresetsKey)
        }
    }
    private func loadHUDPresets() {
        guard let data = UserDefaults.standard.data(forKey: hudPresetsKey),
              let saved = try? JSONDecoder().decode([HUDPreset].self, from: data) else { return }
        hudPresets = saved
    }

    private func persistHUDRefresh() {
        UserDefaults.standard.set(hudRefreshInterval, forKey: hudRefreshKey)
    }
    private func loadHUDRefresh() {
        let v = UserDefaults.standard.double(forKey: hudRefreshKey)
        if v > 0 { hudRefreshInterval = v }
    }

    func resetHUDLayout() { hudLayout = HUDLayout() }
    func resetHUDConfig() { hudConfig = HUDViewConfig() }

    // MARK: - Preset actions

    func savePresetAsNew(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let preset = HUDPreset(id: UUID(), name: trimmed, layout: hudLayout, config: hudConfig)
        hudPresets.append(preset)
    }

    func applyPreset(_ preset: HUDPreset) {
        hudLayout = preset.layout
        hudConfig = preset.config
        pushCurrentScreenToGlasses()
    }

    func updatePreset(id: UUID) {
        guard let idx = hudPresets.firstIndex(where: { $0.id == id }) else { return }
        hudPresets[idx].layout = hudLayout
        hudPresets[idx].config = hudConfig
        pushCurrentScreenToGlasses()
    }

    func deletePreset(id: UUID) {
        hudPresets.removeAll { $0.id == id }
    }

    // MARK: - Device control

    func startScanning() { sdkStatus = "Scanning…"; activeLook.startScanning() }
    func stopScanning()  { sdkStatus = "Idle";      activeLook.stopScanning()  }

    func connectGlasses(named name: String? = nil) {
        lastError = nil
        sdkStatus = "Connecting…"
        activeLook.connectOrScan(named: name) { [weak self] err in
            guard let self else { return }
            if let err { self.lastError = err.localizedDescription; self.sdkStatus = "Error"; return }
            self.connectedGlassesName = name ?? (self.discoveredGlasses.first ?? "ENGO 2")
            self.sdkStatus = "Connected"
            self.applyBrightness()
            // Load ALooK assets if demo-cfg.txt is bundled, then select ALooK
            self.activeLook.loadALooKFromBundleIfAvailable()
            self.activeLook.cfgSet("ALooK")
        }
    }

    func disconnectGlasses() {
        activeLook.disconnect()
        connectedGlassesName = nil
        sdkStatus = "Disconnected"
        stopHUDTimer()
    }

    func applyBrightness() {
        activeLook.send(commands: [.init(kind: .luma(max(1, min(15, brightness))))])
    }

    // MARK: - Workout lifecycle

    func startWorkout() {
        // No metric validation needed - using fixed custom layout
        
        // Configure HUD service if needed
        if !hudService.isConfigured {
            hudService.configureVisualAssets()
        }
        
        isWorkoutRunning = true
        isWorkoutPaused = false
        lastError = nil

        elapsed = 0
        hrSampleCount = 0
        gpsSampleCount = 0
        lastHRAt = nil
        lastGPSAt = nil
        workoutStartDate = Date()
        hrSum = 0
        hrSamples = 0

        location.requestAuthorizationIfNeeded()
        location.start()
        Task {
            try? await health.requestAuthorizationIfNeeded()
            health.setSessionWindow(start: Date())
            health.startStreams()
        }
        bleHR.start()

        // If you want auto-start ring on workout, uncomment:
        // colmi.start()

        // Start workout with countdown and custom layout
        hudService.startWorkout(selectedMetrics: [])

        // HUD page rendering removed; countdown only

        tick?.cancel()
        tick = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                self.elapsed += 1

                if self.simulateData {
                    self.heartRate = 125 + Int(10 * sin(self.elapsed / 8.0))
                    self.paceMinPerKm = 5.5
                    self.distanceKm += 0.01
                    self.lastHRAt = Date(); self.lastGPSAt = Date()
                    self.hrSampleCount += 1; self.gpsSampleCount += 1
                }

                self.hrSum += max(0, self.heartRate)
                self.hrSamples += 1
                
                // Update HUD with live data (throttled)
                self.updateHUDWithLiveData()
            }

        // Don't start HUD timer - we're using real-time updates instead
        // startHUDTimer()
        
        // Show countdown on glasses when workout starts
        if isConnectedToGlasses {
            startCountdown()
        }
    }
    
    // MARK: - HUD Updates
    
    private var lastHUDUpdate: Date = Date.distantPast
    private let hudUpdateInterval: TimeInterval = 1.0 // Update HUD every 1 second
    
    private func updateHUDWithLiveData() {
        guard isConnectedToGlasses && isWorkoutRunning && hudService.isConfigured else { return }
        
        // Throttle updates to prevent excessive refreshing
        let now = Date()
        guard now.timeIntervalSince(lastHUDUpdate) >= hudUpdateInterval else { return }
        lastHUDUpdate = now
        
        // Format time as HH:MM:SS
        let timeString = String(format: "%02d:%02d:%02d", 
                               Int(elapsed) / 3600, 
                               (Int(elapsed) % 3600) / 60, 
                               Int(elapsed) % 60)
        
        // Format elevation (placeholder - would need elevation data)
        let elevationString = "0 m"
        
        // Format pace
        let paceString = paceMinPerKm > 0 && paceMinPerKm.isFinite ? 
            String(format: "%d:%02d /km", Int(paceMinPerKm), Int((paceMinPerKm.truncatingRemainder(dividingBy: 1)) * 60)) :
            "0:00 /km"
        
        // Format distance
        let distanceString = String(format: "%.2f km", distanceKm)
        
        // Update the custom layout
        hudService.renderCustomLayout(
            time: timeString,
            elevation: elevationString,
            pace: paceString,
            distance: distanceString
        )
    }

    func stopWorkout() {
        isWorkoutRunning = false
        isWorkoutPaused = false

        let avg = hrSamples > 0 ? Int(Double(hrSum) / Double(hrSamples)) : nil
        let rec = WorkoutRecord(
            date: workoutStartDate ?? Date(),
            duration: elapsed,
            distanceKm: distanceKm,
            avgHR: avg,
            notes: nil
        )
        workouts.add(rec)
        workoutStartDate = nil

        tick?.cancel(); tick = nil

        health.stopStreams()
        health.setSessionWindow(start: nil)

        bleHR.stop()
        // colmi.stop() // If you want to stop ring on workout end, uncomment.

        location.stop()
        stopHUDTimer()
        
        // Clear HUD display
        hudService.clearScreen()
    }
    
    func pauseWorkout() {
        isWorkoutPaused = true
        tick?.cancel()
        health.stopStreams()
        bleHR.stop()
        location.stop()
        stopHUDTimer()
    }
    
    func resumeWorkout() {
        isWorkoutPaused = false
        
        // Resume services
        Task {
            health.startStreams()
        }
        bleHR.start()
        location.start()
        
        // Restart timer
        tick?.cancel()
        tick = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                self.elapsed += 1

                if self.simulateData {
                    self.heartRate = 125 + Int(10 * sin(self.elapsed / 8.0))
                    self.paceMinPerKm = 5.5
                    self.distanceKm += 0.01
                    self.lastHRAt = Date(); self.lastGPSAt = Date()
                    self.hrSampleCount += 1; self.gpsSampleCount += 1
                }

                self.hrSum += max(0, self.heartRate)
                self.hrSamples += 1
            }
        
        // HUD page rendering removed; countdown only
    }

    // MARK: - HUD

    func applySelectedMetrics() {
        // Reset all metrics first
        hudConfig.showElapsed = false
        hudConfig.showPace = false
        hudConfig.showHR = false
        hudConfig.showDistance = false
        
        // Enable only selected metrics (max 2)
        let selectedArray = Array(selectedMetrics)
        for (index, metric) in selectedArray.enumerated() {
            if index >= 2 { break } // Limit to 2 metrics
            
            switch metric {
            case "Heart Rate":
                hudConfig.showHR = true
            case "Pace":
                hudConfig.showPace = true
            case "Distance":
                hudConfig.showDistance = true
            case "Time":
                hudConfig.showElapsed = true
            default:
                break
            }
        }
    }
    
    func pushCurrentScreenToGlasses() { sendHUDFrameRaw() }
    
    // MARK: - Countdown & HUD Service
    
    @Published var isCountingDown = false
    @Published var selectedMetrics: Set<String> = [] // Track which metrics user selected
    private lazy var hudService = ActiveLookHUDService(activeLookService: activeLook)
    
    private func startCountdown() {
        isCountingDown = true
        showCountdownOnGlasses(count: 3)
    }
    
    private func showCountdownOnGlasses(count: Int) {
        let color: Int = hudLayout.colorHigh
        var cmds: [ALCommand] = [.init(kind: .clear)]
        
        let countText = count == 0 ? "Go!" : "\(count)"
        
        // Position countdown in bottom-right corner
        let x = 260 // Right-aligned position
        let y = 100 // Bottom position
        
        // Use font 3 for "Go!" and font 4 for numbers
        let font = count == 0 ? 3 : 4
        cmds.append(.init(kind: .text(x: x, y: y, font: font, opt: color, str: countText)))
        
        activeLook.send(commands: cmds)
        
        if count > 0 {
            // Schedule next countdown number after 1 second
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.showCountdownOnGlasses(count: count - 1)
            }
        } else {
            // Countdown finished, wait 1 second then start the workout HUD
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.isCountingDown = false
                self.pushCurrentScreenToGlasses()
            }
        }
    }

    private func startHUDTimer() {
        hudTimer?.cancel()
        let interval = max(0.3, min(5.0, hudRefreshInterval))
        hudTimer = Timer.publish(every: interval, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.sendHUDFrameRaw() }
    }
    private func stopHUDTimer() { hudTimer?.cancel(); hudTimer = nil }

    private func sendHUDFrameRaw() {
        // Custom HUD display removed. Countdown handled by HUD service.
    }

    private func approxCharWidth(forFont font: Int, layout: HUDLayout) -> Int {
        switch font {
        case 3: return layout.charWidthFont3
        case 2: return layout.charWidthFont2
        case 1: return layout.charWidthFont1
        default: return layout.charWidthFont2
        }
    }
    private func rightAlignedX(_ text: String, font: Int, layout: HUDLayout) -> Int {
        let cw = approxCharWidth(forFont: font, layout: layout)
        let w  = cw * text.count
        return max(0, layout.canvasWidth - layout.rightPadding - w)
    }

    private func paceString(_ pace: Double) -> String {
        guard pace > 0, pace.isFinite else { return "--:-- /km" }
        let s = Int((pace * 60).rounded())
        return String(format: "%d:%02d /km", s/60, s%60)
    }

    private func timeString(_ elapsed: TimeInterval) -> String {
        let s = Int(elapsed), h = s/3600, m = (s%3600)/60, sec = s%60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec)
                     : String(format: "%02d:%02d", m, sec)
    }


    func runConnectionTest() { activeLook.runConnectionTest() }

    func isFresh(_ date: Date?, within seconds: TimeInterval) -> Bool {
        guard let d = date else { return false }
        return Date().timeIntervalSince(d) <= seconds
    }

    func calibrationNudge(dx: Int16, dy: Int16) {
        activeLook.nudgeShift(dx: dx, dy: dy)
        pushCurrentScreenToGlasses()
    }

    func calibrationSet(x: Int16, y: Int16) {
        activeLook.setShiftAbsolute(x: x, y: y)
        pushCurrentScreenToGlasses()
    }

    func calibrationReset() {
        activeLook.resetShift()
        pushCurrentScreenToGlasses()
    }

    func calibrationGet() -> (Int16, Int16) {
        activeLook.currentShift()
    }
}

struct HUDScreen: Identifiable, Hashable {
    enum Kind: String, CaseIterable, Hashable { case workout, intervals, navigation }
    var id = UUID()
    var title: String
    var subtitle: String
    var kind: Kind
    var isEnabled: Bool
    var font: Int
    var brightness: Int
}

