//
//  BLEManager.swift
//  IJAI
//
//  Created by Samuel Boniface on 11/08/2025.
//

import Foundation
import CoreBluetooth

final class BLEManager: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    private var central: CBCentralManager!
    private var peripherals: [UUID: CBPeripheral] = [:]

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            // Optional: start scanning for devices
            break
        default:
            break
        }
    }
}
