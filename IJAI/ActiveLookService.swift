//
//  ActiveLookService.swift
//  IJAI
//
//  Connection manager for ActiveLook/ENGO glasses, optimized:
//  - Single-scan → connect state machine (+ timeout)
//  - Auto-reconnect via SerializedGlasses
//  - Battery / Flow / Gesture subscriptions
//  - Page-based HUD (Workout page) + calibration shift
//  - Back-pressure when flow-control reports overflow
//  - Optional Auto-Brightness (ALS)
//

import Foundation
import Combine

#if canImport(ActiveLookSDK)
import ActiveLookSDK
#endif

// Optional developer command model (kept for diagnostics)
struct ALCommand: Equatable {
    enum Kind: Equatable {
        case clear
        case luma(Int)
        case text(x: Int, y: Int, font: Int, opt: Int, str: String)
        case imgDisplay(id: Int, x: Int, y: Int)
    }
    let kind: Kind
}

final class ActiveLookService {

    // MARK: - Public publishers for AppModel/UI
    private let stateSubject = CurrentValueSubject<Bool, Never>(false)
    var isConnected: AnyPublisher<Bool, Never> { stateSubject.eraseToAnyPublisher() }

    private let discoveredSubject = CurrentValueSubject<[String], Never>([])
    var discoveredNames: AnyPublisher<[String], Never> { discoveredSubject.eraseToAnyPublisher() }

    private let logSubject = CurrentValueSubject<[String], Never>([])
    var logs: AnyPublisher<[String], Never> { logSubject.eraseToAnyPublisher() }

    private let batterySubject = CurrentValueSubject<Int?, Never>(nil)
    var batteryLevel: AnyPublisher<Int?, Never> { batterySubject.eraseToAnyPublisher() }

    #if canImport(ActiveLookSDK)
    private let flowSubject = CurrentValueSubject<FlowControlState?, Never>(nil)
    var flowState: AnyPublisher<FlowControlState?, Never> { flowSubject.eraseToAnyPublisher() }
    #endif

    private let lastGestureSubject = CurrentValueSubject<Date?, Never>(nil)
    var lastGestureAt: AnyPublisher<Date?, Never> { lastGestureSubject.eraseToAnyPublisher() }

    // MARK: - Logging
    private func log(_ s: String) {
        var lines = logSubject.value
        let ts = Date().formatted(date: .omitted, time: .standard)
        lines.append("[\(ts)] \(s)")
        if lines.count > 300 { lines.removeFirst(lines.count - 300) }
        logSubject.send(lines)
        print("AL:", s)
    }

    // MARK: - Connection state machine
    private enum ConnState: CustomStringConvertible {
        case idle
        case scanning
        case connecting(name: String, id: UUID?)
        case connected(name: String, id: UUID?)
        var description: String {
            switch self {
            case .idle: return "idle"
            case .scanning: return "scanning"
            case let .connecting(n, _): return "connecting(\(n))"
            case let .connected(n, _): return "connected(\(n))"
            }
        }
    }
    private var connState: ConnState = .idle
    private var pendingTargetName: String?
    private var connectionCompletion: ((Error?) -> Void)?
    private var connectTimeout: Timer?
    private var seenIdentifiers = Set<UUID>()

    // MARK: - SDK handles
    #if canImport(ActiveLookSDK)
    private var sdk: ActiveLookSDK!
    fileprivate var glasses: Glasses?
    #endif

    // Persisted auto-reconnect & calibration
    private let kSerialized = "AL_Serialized"
    private let kShiftX = "al.shiftX"
    private let kShiftY = "al.shiftY"
    private(set) var userShiftX: Int16 = 0
    private(set) var userShiftY: Int16 = 0

    // MARK: - Workout Page & Layout IDs
    private let pageWorkout: UInt8 = 1
    private let layoutHR: UInt8    = 10
    private let layoutPace: UInt8  = 11
    private let layoutDist: UInt8  = 12
    private let layoutTime: UInt8  = 13

    // Layout positions - Bottom-right positioning using 3D Half layouts
    private let xHR: Int16   = 157; private let yHR: UInt8   = 33   // 3D Half L1 (bottom-right)
    private let xPace: Int16 = 30;  private let yPace: UInt8 = 33   // 3D Half L2 (bottom-left)  
    private let xDist: Int16 = 157; private let yDist: UInt8 = 95   // 3D Half M1 (middle-right)
    private let xTime: Int16 = 30;  private let yTime: UInt8 = 95   // 3D Half M2 (middle-left)

    private let fontLarge: UInt8 = 1
    private let fontMed: UInt8   = 1
    private let fg: UInt8        = 15
    private let bg: UInt8        = 0

    private var workoutPageReady = false

    // MARK: - Back-pressure / throttling
    private var lastHUDPushAt: Date = .distantPast
    private var minHUDInterval: TimeInterval = 0.35 // throttle by default
    private var overflowRelaxUntil: Date = .distantPast

    // MARK: - Init
    init() {
        if let x = UserDefaults.standard.object(forKey: kShiftX) as? Int { userShiftX = Int16(clamping: x) }
        if let y = UserDefaults.standard.object(forKey: kShiftY) as? Int { userShiftY = Int16(clamping: y) }

        #if canImport(ActiveLookSDK)
        do {
            sdk = try ActiveLookSDK.shared(
                reserved: "",
                onUpdateStartCallback: { [weak self] u in self?.log("Update start: \(u.getState())") },
                onUpdateAvailableCallback: { [weak self] u, accept in
                    self?.log("Update available → FW \(u.getTargetFirmwareVersion()) / CFG \(u.getTargetConfigurationVersion())")
                    accept() // auto-accept updates (optional)
                },
                onUpdateProgressCallback: { [weak self] u in
                    self?.log("Update progress \(Int(u.getProgress()*100))%")
                },
                onUpdateSuccessCallback: { [weak self] _ in self?.log("Update success") },
                onUpdateFailureCallback: { [weak self] u in self?.log("Update failed: \(u.getState())") }
            )
            log("SDK initialized.")
        } catch {
            sdk = try? ActiveLookSDK.shared()
            log("SDK shared() reused. (\(error.localizedDescription))")
        }

        tryAutoReconnect()
        #else
        log("Running in STUB mode (no SDK).")
        #endif
    }

    // MARK: - Scan
    func startScanning() {
        #if canImport(ActiveLookSDK)
        if case .connecting = connState { log("startScanning() ignored – \(connState)"); return }
        if case .connected  = connState { log("startScanning() ignored – \(connState)"); return }

        if sdk.isScanning() {
            log("Already scanning (SDK).")
            connState = .scanning
            return
        }
        discoveredSubject.send([]); seenIdentifiers.removeAll()
        connState = .scanning
        log("Scanning…")

        sdk.startScanning(
            onGlassesDiscovered: { [weak self] (dg: DiscoveredGlasses) in
                guard let self else { return }
                if self.seenIdentifiers.contains(dg.identifier) { return }
                self.seenIdentifiers.insert(dg.identifier)

                var list = self.discoveredSubject.value
                if !list.contains(dg.name) { list.append(dg.name) }
                self.discoveredSubject.send(list)
                self.log("Discovered: \(dg.name)")

                if case .scanning = self.connState {
                    if let wanted = self.pendingTargetName, dg.name == wanted {
                        self.connect(to: dg)
                    } else if self.pendingTargetName == nil {
                        self.connect(to: dg) // first seen
                    }
                }
            },
            onScanError: { [weak self] err in
                self?.log("Scan error: \(err.localizedDescription)")
                self?.connState = .idle
            }
        )
        #else
        discoveredSubject.send(["ENGO_2_DUMMY"])
        log("STUB: scanning (fake device).")
        #endif
    }

    func stopScanning() {
        #if canImport(ActiveLookSDK)
        if sdk.isScanning() {
            sdk.stopScanning()
            log("Stopped scanning.")
        }
        if case .scanning = connState { connState = .idle }
        #endif
    }

    // MARK: - Connect entry points
    func connectOrScan(named name: String? = nil, completion: ((Error?) -> Void)? = nil) {
        pendingTargetName = name

        if case let .connected(current, _) = connState, name == nil || name == current {
            completion?(nil); return
        }
        if case .connecting = connState {
            log("connectOrScan ignored – already connecting.")
            return
        }
        connectionCompletion = completion
        startScanning()
    }

    func tryAutoReconnect() {
        #if canImport(ActiveLookSDK)
        guard let sg = UserDefaults.standard.data(forKey: kSerialized) else {
            log("No serialized glasses saved; skip auto-reconnect.")
            return
        }
        log("Attempt auto-reconnect using serialized token…")
        sdk.connect(using: sg,
                    onGlassesConnected: { [weak self] g in
                        self?.finishConnectedSetup(glasses: g)
                        self?.connectionCompletion?(nil)
                        self?.connectionCompletion = nil
                    },
                    onGlassesDisconnected: { [weak self] in
                        self?.log("Disconnected (serialized path).")
                        self?.stateSubject.send(false)
                        self?.glasses = nil
                        self?.connState = .idle
                    },
                    onConnectionError: { [weak self] err in
                        self?.log("Auto-reconnect failed: \(err.localizedDescription)")
                        self?.stateSubject.send(false)
                        self?.glasses = nil
                        self?.connState = .idle
                    })
        #endif
    }

    func forgetSavedDevice() {
        UserDefaults.standard.removeObject(forKey: kSerialized)
        log("Forgot saved device handle.")
    }

    // MARK: - Internal connect
    #if canImport(ActiveLookSDK)
    private func connect(to dg: DiscoveredGlasses) {
        if case .connecting = connState { return }
        if sdk.isScanning() { sdk.stopScanning(); log("Stopped scanning (before connect).") }

        connState = .connecting(name: dg.name, id: dg.identifier)
        log("Connecting to \(dg.name)…")
        startConnectTimeout(for: dg.name)

        dg.connect(
            onGlassesConnected: { [weak self] (g: Glasses) in
                self?.finishConnectedSetup(glasses: g)
                self?.connectionCompletion?(nil)
                self?.connectionCompletion = nil
            },
            onGlassesDisconnected: { [weak self] in
                self?.cancelConnectTimeout()
                self?.log("Disconnected (callback).")
                self?.stateSubject.send(false)
                self?.glasses = nil
                self?.connState = .idle
            },
            onConnectionError: { [weak self] err in
                self?.cancelConnectTimeout()
                self?.log("Connection error: \(err.localizedDescription)")
                self?.stateSubject.send(false)
                self?.glasses = nil
                self?.connState = .idle
                self?.connectionCompletion?(err)
                self?.connectionCompletion = nil
            }
        )
    }

    private func finishConnectedSetup(glasses g: Glasses) {
        cancelConnectTimeout()
        self.glasses = g
        self.stateSubject.send(true)
        self.connState = .connected(name: g.name, id: g.identifier)
        self.log("Connected: \(g.name)")

        // Persist serialized handle
        if let sg = try? g.getSerializedGlasses() {
            UserDefaults.standard.set(sg, forKey: kSerialized)
            self.log("Saved serialized handle.")
        }

        // Monitor disconnect
        g.onDisconnect { [weak self] in
            self?.log("Disconnected.")
            self?.stateSubject.send(false)
            self?.glasses = nil
            self?.connState = .idle
        }

        // Baseline display + calibration
        g.luma(level: 12)
        g.clear()
        if userShiftX != 0 || userShiftY != 0 {
            g.shift(x: userShiftX, y: userShiftY)
            self.log("Applied shift x:\(userShiftX) y:\(userShiftY)")
        }

        // Subscriptions
        g.subscribeToBatteryLevelNotifications { [weak self] level in
            self?.batterySubject.send(level)
        }
        g.subscribeToFlowControlNotifications { [weak self] state in
            self?.flowSubject.send(state)
            if state == .overflow {
                self?.overflowRelaxUntil = Date().addingTimeInterval(3.0)
                self?.minHUDInterval = 0.60
                self?.log("Flow overflow → relaxing HUD updates temporarily.")
            } else {
                self?.minHUDInterval = 0.35
            }
        }
        g.subscribeToSensorInterfaceNotifications { [weak self] in
            self?.lastGestureSubject.send(Date())
        }

        // Install workout page & push clean frame
        self.setupWorkoutPageIfNeeded()
        self.clear()

        // FYI info
        g.vers { [weak self] v in self?.log("FW \(v.firmwareVersion)") }
        g.settings { [weak self] s in self?.log("Luma \(s.luma) shift(\(s.xShift),\(s.yShift))") }
    }
    #endif

    private func startConnectTimeout(for name: String) {
        cancelConnectTimeout()
        connectTimeout = Timer.scheduledTimer(withTimeInterval: 10, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.log("Connection to \(name) timed out.")
            self.stateSubject.send(false)
            #if canImport(ActiveLookSDK)
            self.glasses = nil
            #endif
            self.connState = .idle
            self.startScanning()
            self.connectionCompletion?(NSError(domain: "ActiveLookService", code: -1001, userInfo: [NSLocalizedDescriptionKey: "Connection timed out"]))
            self.connectionCompletion = nil
        }
    }

    private func cancelConnectTimeout() {
        connectTimeout?.invalidate()
        connectTimeout = nil
    }

    func disconnect() {
        cancelConnectTimeout()
        stopScanning()
        #if canImport(ActiveLookSDK)
        glasses?.disconnect()
        glasses = nil
        #endif
        stateSubject.send(false)
        connState = .idle
        pendingTargetName = nil
        workoutPageReady = false
    }

    // MARK: - HUD Page engine

    private func setupWorkoutPageIfNeeded() {
        #if canImport(ActiveLookSDK)
        guard let g = glasses, !workoutPageReady else { return }
        log("Setting up Workout page…")

        // 3D Half layout parameters - positioned in bottom-right area
        let lpHR = LayoutParameters(id: layoutHR, x: UInt16(xHR), y: yHR, width: 117, height: 35, foregroundColor: fg, backgroundColor: bg, font: 2, textValid: true, textX: 87, textY: 38, textRotation: .topLR, textOpacity: true)
        let lpP  = LayoutParameters(id: layoutPace, x: UInt16(xPace), y: yPace, width: 117, height: 35, foregroundColor: fg, backgroundColor: bg, font: 2, textValid: true, textX: 87, textY: 38, textRotation: .topLR, textOpacity: true)
        let lpD  = LayoutParameters(id: layoutDist, x: UInt16(xDist), y: yDist, width: 117, height: 35, foregroundColor: fg, backgroundColor: bg, font: 2, textValid: true, textX: 87, textY: 38, textRotation: .topLR, textOpacity: true)
        let lpT  = LayoutParameters(id: layoutTime, x: UInt16(xTime), y: yTime, width: 117, height: 35, foregroundColor: fg, backgroundColor: bg, font: 2, textValid: true, textX: 87, textY: 38, textRotation: .topLR, textOpacity: true)

        g.layoutSave(parameters: lpHR)
        g.layoutSave(parameters: lpP)
        g.layoutSave(parameters: lpD)
        g.layoutSave(parameters: lpT)

        g.pageSave(id: pageWorkout,
                   layoutIds: [layoutHR, layoutPace, layoutDist, layoutTime],
                   xs:        [xHR,      xPace,      xDist,       xTime      ],
                   ys:        [yHR,      yPace,      yDist,       yTime      ])

        workoutPageReady = true
        log("Workout page ready.")
        #endif
    }

    private func pageDisplay(hr: Int, paceText: String, distText: String, timeText: String) {
        #if canImport(ActiveLookSDK)
        guard let g = glasses else { return }
        // Apply calibration each update (cheap & ensures consistency after nudge)
        if userShiftX != 0 || userShiftY != 0 { g.shift(x: userShiftX, y: userShiftY) }
        g.pageClearAndDisplay(id: pageWorkout, texts: ["\(max(0, hr)) bpm", paceText, distText, timeText])
        
        // Display icons beside each metric in bottom-right layout
        displayIconsForLayout()
        #endif
    }
    
    /// Display icons beside metrics in the bottom-right layout
    private func displayIconsForLayout() {
        #if canImport(ActiveLookSDK)
        guard let g = glasses else { return }
        
        // Icon IDs from ALooK system
        let heartIconId: UInt8 = 1      // Heart rate icon
        let paceIconId: UInt8 = 17      // Pace icon  
        let distanceIconId: UInt8 = 9   // Distance icon
        let timeIconId: UInt8 = 8       // Time/chrono icon
        
        // Display icons at layout positions (offset to left of text)
        g.imgDisplay(id: heartIconId, x: Int16(xHR - 30), y: Int16(yHR))      // Heart rate icon
        g.imgDisplay(id: paceIconId, x: Int16(xPace - 30), y: Int16(yPace))   // Pace icon
        g.imgDisplay(id: distanceIconId, x: Int16(xDist - 30), y: Int16(yDist)) // Distance icon  
        g.imgDisplay(id: timeIconId, x: Int16(xTime - 30), y: Int16(yTime))   // Time icon
        #endif
    }

    /// Public HUD update – coalesced & back-pressured
    func sendWorkoutHUD(hr: Int, pace: Double, distKm: Double, elapsed: TimeInterval, brightness: Int?) {
        // throttle: if we just pushed, bail
        let now = Date()
        let floorInterval = now < overflowRelaxUntil ? max(minHUDInterval, 0.6) : minHUDInterval
        guard now.timeIntervalSince(lastHUDPushAt) >= floorInterval else { return }
        lastHUDPushAt = now

        #if canImport(ActiveLookSDK)
        guard glasses != nil else { return }
        setupWorkoutPageIfNeeded()

        if let b = brightness {
            setLumaAbsolute(UInt8(max(1, min(15, b))))
        }

        let paceText = pace > 0 ? paceString(pace) : "--:-- /km"
        let distText = String(format: "%.2f km", distKm)
        let timeText = timeString(elapsed)

        pageDisplay(hr: hr, paceText: paceText, distText: distText, timeText: timeText)
        #endif
    }

    // MARK: - Developer/Debug helpers

    func clear() {
        #if canImport(ActiveLookSDK)
        glasses?.clear()
        #endif
        log("Clear display.")
    }

    /// Configure visual assets
    func cfgSet(_ name: String) {
        #if canImport(ActiveLookSDK)
        glasses?.cfgSet(name: name)
        #endif
        log("Set config to: \(name)")
    }
    
    // Load ALooK visual assets from bundled demo-cfg.txt if present
    func loadALooKFromBundleIfAvailable() {
        guard let url = Bundle.main.url(forResource: "demo-cfg", withExtension: "txt") else { return }
        do {
            let cfg = try String(contentsOf: url)
            let lines = cfg.components(separatedBy: "\n")
            #if canImport(ActiveLookSDK)
            glasses?.loadConfiguration(cfg: lines)
            #endif
            log("Loaded ALooK demo-cfg from bundle (")
        } catch {
            log("Failed to load demo-cfg.txt: \(error.localizedDescription)")
        }
    }

    func send(commands: [ALCommand]) {
        #if canImport(ActiveLookSDK)
        guard let g = glasses else { return }
        g.holdFlush(holdFlush: .HOLD)
        for c in commands {
            switch c.kind {
            case .clear:
                g.clear()
            case let .luma(v):
                g.luma(level: UInt8(max(0, min(15, v))))
            case let .text(x, y, font, opt, str):
                g.txt(x: Int16(clamping: x), y: Int16(clamping: y),
                      rotation: .topLR, font: UInt8(clamping: font),
                      color: UInt8(max(1, min(15, opt))), string: str)
            case let .imgDisplay(id, x, y):
                g.imgDisplay(id: UInt8(clamping: id), x: Int16(clamping: x), y: Int16(clamping: y))
            }
        }
        g.holdFlush(holdFlush: .FLUSH)
        #endif
    }

    func runConnectionTest() {
        #if canImport(ActiveLookSDK)
        guard let g = glasses else { return }
        log("Test: luma 12, HELLO, demo cross")
        g.luma(level: 12)
        g.txt(x: 40, y: 80, rotation: .topLR, font: 3, color: 15, string: "HELLO ENGO")
        g.demo(pattern: .cross)
        g.battery { [weak self] level in self?.log("Battery: \(level)%") }
        #endif
    }
}

// MARK: - Calibration & Brightness API

extension ActiveLookService {
    func setShiftAbsolute(x: Int16, y: Int16) {
        userShiftX = x; userShiftY = y
        UserDefaults.standard.set(Int(x), forKey: kShiftX)
        UserDefaults.standard.set(Int(y), forKey: kShiftY)
        #if canImport(ActiveLookSDK)
        glasses?.shift(x: x, y: y)
        #endif
        log("Shift set x:\(x) y:\(y)")
    }

    func nudgeShift(dx: Int16, dy: Int16) {
        let nx = userShiftX &+ dx
        let ny = userShiftY &+ dy
        setShiftAbsolute(x: nx, y: ny)
    }

    func resetShift() {
        setShiftAbsolute(x: 0, y: 0)
        log("Shift reset to 0,0")
    }

    func currentShift() -> (Int16, Int16) { (userShiftX, userShiftY) }

    func setLumaAbsolute(_ v: UInt8) {
        #if canImport(ActiveLookSDK)
        glasses?.luma(level: v)
        #endif
        log("Luma set to \(v)")
    }

    /// Optional: let the glasses auto-adjust brightness outdoors
    func enableAutoBrightness(_ on: Bool) {
        #if canImport(ActiveLookSDK)
        glasses?.als(enabled: on)
        #endif
        log("ALS (auto-brightness) \(on ? "enabled" : "disabled")")
    }
}

// MARK: - String helpers

private extension ActiveLookService {
    func paceString(_ paceMinPerKm: Double) -> String {
        let totalSec = Int((paceMinPerKm * 60).rounded())
        let mm = totalSec / 60
        let ss = totalSec % 60
        return String(format: "%d:%02d /km", mm, ss)
    }

    func timeString(_ elapsed: TimeInterval) -> String {
        let s = Int(elapsed)
        let h = s / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec)
                     : String(format: "%02d:%02d", m, sec)
    }
}
