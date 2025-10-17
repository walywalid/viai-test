//
//  BLEHeartRateService.swift
//  IJAI
//
//  Created by Samuel Boniface on 11/08/2025.
//

import Foundation
import CoreBluetooth
import Combine

/// Real-time BLE Heart Rate (HRS 0x180D, Measurement 0x2A37)
final class BLEHeartRateService: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {

    static let shared = BLEHeartRateService()

    // Published values
    private let hrSubject = CurrentValueSubject<Int?, Never>(nil)
    var heartRateBPM: AnyPublisher<Int?, Never> { hrSubject.eraseToAnyPublisher() }

    private let deviceNameSubject = CurrentValueSubject<String?, Never>(nil)
    var connectedDeviceName: AnyPublisher<String?, Never> { deviceNameSubject.eraseToAnyPublisher() }

    // CoreBluetooth
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?

    // UUIDs
    private let heartRateService = CBUUID(string: "180D")
    private let measurementChar   = CBUUID(string: "2A37")

    private var isScanning = false

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
        print("BLEHR: init central")
    }

    // MARK: Public API

    /// Start scanning for any Heart Rate Service device
    func start() {
        // Mark intent to scan FIRST, so poweredOn transition can resume it.
        isScanning = true

        switch central.state {
        case .poweredOn:
            if peripheral != nil { return }
            print("BLEHR: starting scan (HRS 180D)")
            central.scanForPeripherals(withServices: [heartRateService],
                                       options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        case .resetting, .unknown:
            print("BLEHR: central not ready yet (\(central.state.rawValue)); will start on poweredOn")
        case .unsupported: print("BLEHR: Bluetooth unsupported"); isScanning = false
        case .unauthorized: print("BLEHR: Bluetooth unauthorized (Settings → Privacy → Bluetooth)")
        case .poweredOff: print("BLEHR: Bluetooth OFF – turn it on in Control Center")
        @unknown default: break
        }
    }

    func stop() {
        print("BLEHR: stop")
        isScanning = false
        if let p = peripheral { central.cancelPeripheralConnection(p) }
        peripheral = nil
        deviceNameSubject.send(nil)
        hrSubject.send(nil)
        central.stopScan()
    }

    // MARK: CBCentralManagerDelegate

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        print("BLEHR: central state \(central.state.rawValue)")
        if central.state == .poweredOn, isScanning {
            // resume scan if we were waiting
            start()
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover p: CBPeripheral,
                        advertisementData: [String : Any],
                        rssi RSSI: NSNumber) {
        let name = p.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? "Unknown"
        print("BLEHR: discovered \(name) RSSI \(RSSI)")
        self.peripheral = p
        central.stopScan()
        central.connect(p, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        print("BLEHR: connected \(p.name ?? "device") – discovering services")
        p.delegate = self
        deviceNameSubject.send(p.name)
        p.discoverServices([heartRateService])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        print("BLEHR: fail to connect \(error?.localizedDescription ?? "-")")
        deviceNameSubject.send(nil)
        hrSubject.send(nil)
        peripheral = nil
        if isScanning { start() }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        print("BLEHR: disconnected \(error?.localizedDescription ?? "-")")
        deviceNameSubject.send(nil)
        hrSubject.send(nil)
        peripheral = nil
        if isScanning { start() }
    }

    // MARK: CBPeripheralDelegate

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error { print("BLEHR: services error \(error.localizedDescription)"); return }
        guard let services = peripheral.services else { return }
        for s in services {
            print("BLEHR: service \(s.uuid)")
            if s.uuid == heartRateService {
                peripheral.discoverCharacteristics([measurementChar], for: s)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService,
                    error: Error?) {
        if let error { print("BLEHR: chars error \(error.localizedDescription)"); return }
        guard let chars = service.characteristics else { return }
        for c in chars {
            print("BLEHR: char \(c.uuid)")
            if c.uuid == measurementChar {
                peripheral.setNotifyValue(true, for: c)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        if let error { print("BLEHR: notify error \(error.localizedDescription)") }
        else { print("BLEHR: notifications \(characteristic.isNotifying ? "ON" : "OFF") for \(characteristic.uuid)") }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error { print("BLEHR: update error \(error.localizedDescription)"); return }
        guard let data = characteristic.value, characteristic.uuid == measurementChar else { return }

        // Parse Heart Rate Measurement (BT Spec)
        let bytes = [UInt8](data)
        guard !bytes.isEmpty else { return }
        let flags = bytes[0]
        let hrIsUInt16 = (flags & 0x01) != 0
        let bpm: Int
        if hrIsUInt16 && bytes.count >= 3 {
            bpm = Int(UInt16(bytes[1]) | (UInt16(bytes[2]) << 8))
        } else if bytes.count >= 2 {
            bpm = Int(bytes[1])
        } else {
            return
        }
        print("BLEHR: BPM \(bpm)")
        hrSubject.send(bpm)
    }
}

