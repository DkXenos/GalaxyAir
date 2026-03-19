//
//  BluetoothManager.swift
//  GalaxyAir
//
//  Created by Jason TIo on 19/03/26.
//

import Foundation
import CoreBluetooth
import Combine

// Configuration Structure matching secrets.json
struct AppConfig: Codable {
    let TARGET_SERVICE_UUID: String
    let TARGET_CHARACTERISTIC_UUID: String
    let AIRPODS_MANUFACTURER_DATA_HEX: String
    let ANC_ON_HEX: String
    let ANC_TRANSPARENCY_HEX: String
    let ANC_OFF_HEX: String
}

class BluetoothManager: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate, CBPeripheralManagerDelegate {
    
    // MARK: - CONFIGURATION LOADER
    // =========================================================================
    
    private var config: AppConfig?
    
    // 1. Service UUID
    private var targetServiceUUID: CBUUID {
        guard let uuidString = config?.TARGET_SERVICE_UUID else { return CBUUID(string: "00001111-0000-1000-8000-00805F9B34FB") }
        return CBUUID(string: uuidString)
    }
    
    // 2. Characteristic UUID
    private var targetCharacteristicUUID: CBUUID {
        guard let uuidString = config?.TARGET_CHARACTERISTIC_UUID else { return CBUUID(string: "00002222-0000-1000-8000-00805F9B34FB") }
        return CBUUID(string: uuidString)
    }
    
    // 3. Manufacturer Data
    private var airpodsManufacturerData: Data {
        guard let hex = config?.AIRPODS_MANUFACTURER_DATA_HEX else { return Data(hexString: "4c00071901020201") ?? Data() }
        return Data(hexString: hex) ?? Data()
    }
    
    // =========================================================================

    @Published var isScanning = false
    @Published var isSpoofing = false
    @Published var discoveredPeripherals: [CBPeripheral] = []
    
    private var centralManager: CBCentralManager!
    private var peripheralManager: CBPeripheralManager!
    private var spoofCharacteristic: CBMutableCharacteristic?
    
    override init() {
        super.init()
        loadSecrets()
        centralManager = CBCentralManager(delegate: self, queue: nil)
        peripheralManager = CBPeripheralManager(delegate: self, queue: nil)
    }
    
    private func loadSecrets() {
        guard let url = Bundle.main.url(forResource: "secrets", withExtension: "json") else {
            print("⚠️ WARNING: secrets.json not found in Bundle. Using default placeholders.")
            print("👉 ACTION REQUIRED: Add 'secrets.json' to your Xcode Target -> Build Phases -> Copy Bundle Resources.")
            return
        }
        
        do {
            let data = try Data(contentsOf: url)
            self.config = try JSONDecoder().decode(AppConfig.self, from: data)
            print("✅ Successfully loaded configuration from secrets.json")
        } catch {
            print("❌ Failed to parse secrets.json: \(error)")
        }
    }
    
    // MARK: - Spoofing / Advertising Logic (Peripheral Mode)
    
    func startSpoofing() {
        guard peripheralManager.state == .poweredOn else {
            print("Bluetooth not ready for spoofing.")
            return
        }
        
        print("Prepare to spoof with Service: \(targetServiceUUID)")
        
        // Setup the Characteristic
        let characteristic = CBMutableCharacteristic(
            type: targetCharacteristicUUID,
            properties: [.read, .write, .notify],
            value: nil,
            permissions: [.readable, .writeable]
        )
        self.spoofCharacteristic = characteristic
        
        // Setup the Service
        let service = CBMutableService(type: targetServiceUUID, primary: true)
        service.characteristics = [characteristic]
        
        peripheralManager.removeAllServices()
        peripheralManager.add(service)
        
        // Start Advertising
        peripheralManager.startAdvertising([
            CBAdvertisementDataLocalNameKey: "Galaxy Pods (Spoofed)", // Name visible to macOS
            CBAdvertisementDataServiceUUIDsKey: [targetServiceUUID],
            CBAdvertisementDataManufacturerDataKey: airpodsManufacturerData
        ])
        
        isSpoofing = true
        print("Spoofing started. Advertising as AirPods...")
    }
    
    func stopSpoofing() {
        peripheralManager.stopAdvertising()
        isSpoofing = false
        print("Spoofing stopped.")
    }
    
    // MARK: - CBPeripheralManagerDelegate
    
    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        if peripheral.state == .poweredOn {
            print("Peripheral Manager (Spoofing) is ready.")
        } else {
            print("Peripheral Manager state: \(peripheral.state.rawValue)")
            if isSpoofing { stopSpoofing() }
        }
    }
    
    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let error = error {
            print("Error adding service: \(error.localizedDescription)")
        } else {
            print("Service added successfully: \(service.uuid)")
        }
    }
    
    func peripheralManagerDidStartAdvertising(_ peripheral: CBPeripheralManager, error: Error?) {
        if let error = error {
            print("Error advertising: \(error.localizedDescription)")
            isSpoofing = false
        } else {
            print("Successfully advertising!")
        }
    }
    
    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for request in requests {
            if request.characteristic.uuid == targetCharacteristicUUID {
                if let value = request.value {
                    let hexReceived = value.hexEncodedString()
                    print("📩 Received Write Request (Hex): \(hexReceived)")
                    
                    self.handleIncomingCommand(hexReceived)
                }
                peripheral.respond(to: request, withResult: .success)
            } else {
                peripheral.respond(to: request, withResult: .attributeNotFound)
            }
        }
    }
    
    // MARK: - Command Processing
    
    private func handleIncomingCommand(_ hex: String) {
        // MARK: ⚠️ MAP YOUR COMMANDS HERE ⚠️
        guard let config = self.config else {
            print("⚠️ Configuration missing. Cannot map commands.")
            return
        }
        
        print("Processing command: \(hex)")
        
        // Normalize hex string to lowercase for comparison
        let normalizedHex = hex.lowercased()
        
        switch normalizedHex {
        case config.ANC_ON_HEX.lowercased():
            print("Triggering ANC ON")
            runGalaxyBudsCommand(["set_noise_controls", "anc"])
            
        case config.ANC_TRANSPARENCY_HEX.lowercased():
            print("Triggering TRANSPARENCY")
            runGalaxyBudsCommand(["set_noise_controls", "ambient"])
            
        case config.ANC_OFF_HEX.lowercased():
            print("Triggering OFF")
            runGalaxyBudsCommand(["set_noise_controls", "off"])
            
        default:
            print("Unknown command received: \(hex)")
            // Fallback: If you want to debug, uncomment below
            // runGalaxyBudsCommand(["set_noise_controls", "anc"])
        }
    }

    // MARK: - Legacy Central Manager (Scanning)
    
    func startScanning() {
        guard centralManager.state == .poweredOn else { return }
        print("Starting scan for peripherals...")
        // Scan for all devices to find the fake AirPods
        centralManager.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
        isScanning = true
    }
    
    func stopScanning() {
        print("Stopping scan.")
        centralManager.stopScan()
        isScanning = false
    }
    
    // MARK: - CBCentralManagerDelegate
    
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            print("Bluetooth is powered on.")
            startScanning()
        case .poweredOff:
            print("Bluetooth is powered off.")
            stopScanning()
        case .unauthorized:
            print("Bluetooth is unauthorized.")
        case .unknown, .resetting, .unsupported:
            print("Bluetooth state is unknown/resetting/unsupported.")
        @unknown default:
            print("A new Bluetooth state is available.")
        }
    }
    
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        // Filter for fake AirPods or Galaxy Buds based on name or manufacturer data
        // For now, let's log everything to debug
        // print("Discovered: \(peripheral.name ?? "Unknown") RSSI: \(RSSI)")
        
        if let name = peripheral.name, name.contains("AirPods") || name.contains("Galaxy") {
             if !discoveredPeripherals.contains(where: { $0.identifier == peripheral.identifier }) {
                 discoveredPeripherals.append(peripheral)
                 print("Found potential target: \(name)")
             }
        }
        
        // Check for Manufacturer Data changes
        if let manufacturerData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data {
            let hexString = manufacturerData.map { String(format: "%02x", $0) }.joined()
            // print("Manufacturer Data: \(hexString)")
            
            // TODO: Replace with actual logic to detect ANC toggle
            // Example match: if hexString.hasPrefix("4c00") { ... }
            
            // For now, we print it to help invalidating the data
            if let name = peripheral.name, name.contains("AirPods") {
                 print("Target (\(name)) Manufacturer Data: \(hexString)")
            }
        }
    }

    // Function to execute shell commands
    private func runGalaxyBudsCommand(_ arguments: [String]) {
        let task = Process()
        task.launchPath = "/usr/local/bin/galaxybudsclient" // Verify path
        task.arguments = arguments
        
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = pipe
        
        do {
            try task.run()
            task.waitUntilExit()
            
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                print("Command Output: \(output)")
            }
        } catch {
            print("Failed to run command: \(error.localizedDescription)")
        }
    }
}

// Extension for Hex string conversion
extension Data {
    init?(hexString: String) {
        let len = hexString.count / 2
        var data = Data(capacity: len)
        var i = hexString.startIndex
        for _ in 0..<len {
            let j = hexString.index(i, offsetBy: 2)
            let bytes = hexString[i..<j]
            if let num = UInt8(bytes, radix: 16) {
                data.append(num)
            } else {
                return nil
            }
            i = j
        }
        self = data
    }
    
    func hexEncodedString() -> String {
        return map { String(format: "%02hhx", $0) }.joined()
    }
}
