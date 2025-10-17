//
//  ColmiGlassesService.swift
//  IJAI
//
//  CoreBluetooth client for Colmi R02-class devices (e.g., rings/glasses clones)
//  Scan by name prefix → connect → poll HR, SpO2, HRV sequentially.
//  Also publishes immediate HR updates whenever HR frames arrive, so UI is responsive.
//

import Foundation
import CoreBluetooth
import Combine

final class ColmiGlassesService: NSObject {

    // MARK: - Public publishers
    let isConnected = CurrentValueSubject<Bool, Never>(false)
    let deviceName  = CurrentValueSubject<String?, Never>(nil)

    let hrSamples   = CurrentValueSubject<[Int], Never>([])
    let spo2Samples = CurrentValueSubject<[Int], Never>([])
    let hrvSamples  = CurrentValueSubject<[Int], Never>([])

    let hrAvg   = CurrentValueSubject<Int?, Never>(nil)
    let spo2Avg = CurrentValueSubject<Int?, Never>(nil)
    let hrvAvg  = CurrentValueSubject<Int?, Never>(nil)

    let logs = CurrentValueSubject<[String], Never>([])

    // MARK: - Config
    var scanNamePrefix: String = "R02"
    var scanTimeout: TimeInterval = 5.0

    // Faster cadence so HR feels live:
    var cyclePause: TimeInterval = 4.0                      // pause after full HR+SpO2+HRV
    var perMetricCollectSeconds: TimeInterval = 1.0         // collection window per metric
    var perMetricMaxSamples: Int = 6                        // cap per metric

    // MARK: - CoreBluetooth
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?

    // Primary (NUS)
    private let nusService = CBUUID(string: "6E40FFF0-B5A3-F393-E0A9-E50E24DCCA9E")
    private let nusRX      = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E") // write
    private let nusTX      = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E") // notify

    // Fallback (FEE7 family)
    private let fee7Service = CBUUID(string: "0000FEE7-0000-1000-8000-00805F9B34FB")
    private let fea2Write   = CBUUID(string: "0000FEA2-0000-1000-8000-00805F9B34FB") // write
    private let fea1Notify  = CBUUID(string: "0000FEA1-0000-1000-8000-00805F9B34FB") // notify
    private let fec9Notify  = CBUUID(string: "0000FEC9-0000-1000-8000-00805F9B34FB") // alt notify

    private var writeChar: CBCharacteristic?
    private var notifyChar: CBCharacteristic?

    private var isScanning = false
    private var wantRunning = false

    // Poll loop task
    private var pollTask: Task<Void, Never>?

    // Sample collection buffer
    private enum MetricKind: UInt8 { case hr = 0x01, spo2 = 0x03, hrv = 0x0A }

    private var pendingCollectKind: MetricKind?
    private var currentSamples: [Int] = []
    private var collectDeadline: Date?

    // Limited debug of raw frames after connect
    private var rawDebugFramesRemaining = 20

    // MARK: - Init
    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
        log("Colmi service init.")
    }

    deinit {
        stop()
    }

    // MARK: - Public API

    func start() {
        wantRunning = true
        if central.state == .poweredOn {
            startScan()
        } else {
            log("Central not powered on yet; will start when ready.")
        }
    }

    func stop() {
        wantRunning = false
        stopScan()
        if let p = peripheral { central.cancelPeripheralConnection(p) }
        peripheral = nil
        deviceName.send(nil)
        isConnected.send(false)
        pollTask?.cancel()
        pollTask = nil
        writeChar = nil
        notifyChar = nil
        pendingCollectKind = nil
        currentSamples.removeAll()
        collectDeadline = nil
    }

    func setScanNamePrefix(_ prefix: String) { scanNamePrefix = prefix }

    // MARK: - Internal helpers

    private func startScan() {
        guard wantRunning else { return }
        guard peripheral == nil else { return }
        guard !isScanning else { return }
        isScanning = true
        log("Scanning for devices with name prefix '\(scanNamePrefix)'…")
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])

        DispatchQueue.main.asyncAfter(deadline: .now() + scanTimeout) { [weak self] in
            guard let self else { return }
            if self.isScanning {
                self.log("Scan timeout; stopping scan.")
                self.stopScan()
                if self.wantRunning && self.peripheral == nil {
                    self.log("Rescanning…")
                    self.startScan()
                }
            }
        }
    }

    private func stopScan() {
        guard isScanning else { return }
        central.stopScan()
        isScanning = false
        log("Stopped scanning.")
    }

    private func connect(_ p: CBPeripheral) {
        stopScan()
        peripheral = p
        p.delegate = self
        deviceName.send(p.name)
        log("Connecting to \(p.name ?? "device")…")
        central.connect(p, options: nil)
    }

    private func discoverServices() {
        guard let p = peripheral else { return }
        log("Discovering services…")
        p.discoverServices([nusService, fee7Service])
    }

    private func beginPollLoopIfReady() {
        guard pollTask == nil, writeChar != nil, notifyChar != nil else { return }
        pollTask = Task { [weak self] in
            await self?.pollLoop()
        }
    }

    private func pollLoopDelay(_ seconds: TimeInterval) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    // MARK: - Protocol framing

    private func commandStart(kind: MetricKind) -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        bytes[0] = 0x69
        bytes[1] = kind.rawValue
        bytes[2] = 0x01 // enable
        bytes[15] = checksum(bytes)
        return Data(bytes)
    }

    private func commandStop(kind: MetricKind) -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        bytes[0] = 0x6A
        bytes[1] = kind.rawValue
        bytes[2] = 0x00
        bytes[15] = checksum(bytes)
        return Data(bytes)
    }

    private func commandKeepAlive() -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        bytes[0] = 0x1E
        bytes[1] = 0x33 // ASCII '3'
        bytes[15] = checksum(bytes)
        return Data(bytes)
    }

    private func checksum(_ frame: [UInt8]) -> UInt8 {
        let sum = frame.prefix(15).reduce(0) { ($0 + UInt16($1)) & 0xFF }
        return UInt8(sum & 0xFF)
    }

    private func write(_ data: Data) {
        guard let p = peripheral, let wc = writeChar else { return }
        let type: CBCharacteristicWriteType = wc.properties.contains(.writeWithoutResponse) ? .withoutResponse : .withResponse
        p.writeValue(data, for: wc, type: type)
    }

    // MARK: - Sample collection

    private func startCollecting(kind: MetricKind) {
        pendingCollectKind = kind
        currentSamples.removeAll(keepingCapacity: true)
        collectDeadline = Date().addingTimeInterval(perMetricCollectSeconds)
    }

    private func finishCollecting(kind: MetricKind) {
        guard pendingCollectKind == kind else { return }
        let samples = currentSamples
        pendingCollectKind = nil
        currentSamples.removeAll()
        collectDeadline = nil

        let avg = samples.isEmpty ? nil : Int((Double(samples.reduce(0,+)) / Double(samples.count)).rounded())
        switch kind {
        case .hr:
            hrSamples.send(samples)
            hrAvg.send(avg)
            log("HR \(samples) avg≈\(avg ?? -1)")
        case .spo2:
            spo2Samples.send(samples)
            spo2Avg.send(avg)
            log("SpO2 \(samples) avg≈\(avg ?? -1)")
        case .hrv:
            hrvSamples.send(samples)
            hrvAvg.send(avg)
            log("HRV \(samples) avg≈\(avg ?? -1)")
        }
    }

    // MARK: - Notify handling

    private func handleNotify(_ data: Data) {
        guard data.count >= 2 else { return }
        let b = [UInt8](data)
        if rawDebugFramesRemaining > 0 {
            rawDebugFramesRemaining -= 1
            log(String(format: "RX: %@", b.prefix(8).map { String(format: "%02X", $0) }.joined(separator: " ")))
        }

        let opcode = b[0]

        switch opcode {
        case 0x69:
            // Real-time reading frame: [0]=0x69, [1]=kind, [2]=err, [3]=value
            guard data.count >= 4 else { return }
            let kindByte = b[1]
            let err = b[2]
            let value = Int(b[3])
            guard err == 0 else { return }

            guard let k = MetricKind(rawValue: kindByte) else { return }

            // Always publish HR immediately for UI responsiveness
            if k == .hr {
                hrAvg.send(value)
            }

            // Add to collection if currently collecting this metric
            if pendingCollectKind == k {
                currentSamples.append(value)
                if currentSamples.count >= perMetricMaxSamples || (collectDeadline != nil && Date() >= collectDeadline!) {
                    finishCollecting(kind: k)
                }
            }

        case 0x1E:
            // One-shot HR on some firmwares: [0]=0x1E, [1]=type?, [2]=bpm
            if data.count >= 3 {
                let bpm = Int(b[2])
                // Publish immediately
                hrAvg.send(bpm)
                if pendingCollectKind == .hr {
                    currentSamples.append(bpm)
                    if currentSamples.count >= perMetricMaxSamples || (collectDeadline != nil && Date() >= collectDeadline!) {
                        finishCollecting(kind: .hr)
                    }
                }
            }

        case 0xA1:
            // Raw stream (PPG/ACC). Not used for this loop; ignore to reduce noise.
            break

        default:
            // Unknown; ignore
            break
        }
    }

    // MARK: - Logging

    private func log(_ s: String) {
        var lines = logs.value
        let ts = Date().formatted(date: .omitted, time: .standard)
        lines.append("[Colmi \(ts)] \(s)")
        if lines.count > 300 { lines.removeFirst(lines.count - 300) }
        logs.send(lines)
        print("Colmi:", s)
    }
}

// MARK: - Poll loop

extension ColmiGlassesService {
    private func metricCycle(_ kind: MetricKind) async -> Bool {
        guard peripheral != nil, writeChar != nil, notifyChar != nil else { return false }

        // Start
        write(commandStart(kind: kind))
        startCollecting(kind: kind)

        // Optional keep-alive while collecting (send once mid-window)
        let halfway = Date().addingTimeInterval(perMetricCollectSeconds / 2.0)

        while pendingCollectKind == kind {
            if Date() >= halfway {
                write(commandKeepAlive())
            }
            try? await Task.sleep(nanoseconds: 120_000_000) // 120ms tick
            if Task.isCancelled { return false }
            if pendingCollectKind == nil { break }
            if let deadline = collectDeadline, Date() >= deadline {
                finishCollecting(kind: kind)
                break
            }
        }

        // Stop
        write(commandStop(kind: kind))
        return true
    }

    fileprivate func pollLoop() async {
        log("Poll loop started.")
        while wantRunning, peripheral != nil, writeChar != nil, notifyChar != nil {
            if Task.isCancelled { break }

            // HR → SpO2 → HRV
            _ = await metricCycle(.hr)
            if Task.isCancelled { break }

            _ = await metricCycle(.spo2)
            if Task.isCancelled { break }

            _ = await metricCycle(.hrv)
            if Task.isCancelled { break }

            await pollLoopDelay(cyclePause)
        }
        log("Poll loop ended.")
    }
}

// MARK: - CBCentralManagerDelegate

extension ColmiGlassesService: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            log("Central powered on.")
            if wantRunning, peripheral == nil { startScan() }
        case .poweredOff:      log("Bluetooth OFF.")
        case .unauthorized:    log("Bluetooth unauthorized.")
        case .unsupported:     log("Bluetooth unsupported on this device.")
        case .resetting:       log("Central resetting.")
        case .unknown:         log("Central unknown state.")
        @unknown default:      log("Central unknown @unknown state.")
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover p: CBPeripheral,
                        advertisementData: [String : Any],
                        rssi RSSI: NSNumber) {

        let name = p.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? ""
        if name.hasPrefix(scanNamePrefix) {
            log("Discovered \(name) RSSI \(RSSI)")
            connect(p)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        log("Connected to \(p.name ?? "device").")
        isConnected.send(true)
        rawDebugFramesRemaining = 20
        discoverServices()
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        log("Failed to connect: \(error?.localizedDescription ?? "-")")
        isConnected.send(false)
        deviceName.send(nil)
        peripheral = nil
        if wantRunning {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
                self?.startScan()
            }
        }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        log("Disconnected: \(error?.localizedDescription ?? "-")")
        isConnected.send(false)
        deviceName.send(nil)
        writeChar = nil
        notifyChar = nil
        pollTask?.cancel(); pollTask = nil
        peripheral = nil
        pendingCollectKind = nil
        currentSamples.removeAll()
        collectDeadline = nil

        if wantRunning {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
                self?.startScan()
            }
        }
    }
}

// MARK: - CBPeripheralDelegate

extension ColmiGlassesService: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error {
            log("Service discovery error: \(error.localizedDescription)")
            central.cancelPeripheralConnection(peripheral)
            return
        }
        guard let services = peripheral.services, !services.isEmpty else {
            log("No services found.")
            central.cancelPeripheralConnection(peripheral)
            return
        }
        var foundNUS = false
        var foundFEE7 = false
        for s in services {
            if s.uuid == nusService { foundNUS = true }
            if s.uuid == fee7Service { foundFEE7 = true }
        }
        if foundNUS, let svc = services.first(where: { $0.uuid == nusService }) {
            log("NUS service found; discovering characteristics.")
            peripheral.discoverCharacteristics([nusRX, nusTX], for: svc)
        } else if foundFEE7, let svc = services.first(where: { $0.uuid == fee7Service }) {
            log("FEE7 service found (no NUS); discovering characteristics.")
            peripheral.discoverCharacteristics([fea2Write, fea1Notify, fec9Notify], for: svc)
        } else {
            log("Neither NUS nor FEE7 services found; disconnecting.")
            central.cancelPeripheralConnection(peripheral)
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService,
                    error: Error?) {
        if let error {
            log("Characteristic discovery error: \(error.localizedDescription)")
            central.cancelPeripheralConnection(peripheral)
            return
        }
        guard let chars = service.characteristics else { return }

        for c in chars {
            if c.uuid == nusRX || c.uuid == fea2Write {
                writeChar = c
                log("Write characteristic: \(c.uuid.uuidString)")
            }
            if c.uuid == nusTX || c.uuid == fea1Notify || c.uuid == fec9Notify {
                notifyChar = c
                log("Notify characteristic: \(c.uuid.uuidString)")
            }
        }

        if let n = notifyChar {
            peripheral.setNotifyValue(true, for: n)
        }

        if writeChar != nil, notifyChar != nil {
            beginPollLoopIfReady()
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateNotificationStateFor characteristic: CBCharacteristic,
                    error: Error?) {
        if let error {
            log("Notify state error: \(error.localizedDescription)")
            return
        }
        log("Notifications \(characteristic.isNotifying ? "ON" : "OFF") for \(characteristic.uuid.uuidString)")
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateValueFor characteristic: CBCharacteristic,
                    error: Error?) {
        if let error {
            log("Update error: \(error.localizedDescription)")
            return
        }
        guard characteristic == notifyChar, let data = characteristic.value else { return }
        handleNotify(data)
    }
}

