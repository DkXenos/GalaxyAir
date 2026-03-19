//
//  MenuBarController.swift
//  GalaxyAir
//
//  Created by Jason TIo on 20/03/26.
//

import Foundation
import AppKit

class MenuBarController: NSObject {
    private var statusItem: NSStatusItem!
    private var bluetoothManager: BluetoothManager
    
    init(bluetoothManager: BluetoothManager) {
        self.bluetoothManager = bluetoothManager
        super.init()
        setupStatusItem()
    }
    
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "beats.headphones", accessibilityDescription: "GalaxyAir")
        }
        
        setupMenu()
    }
    
    private func setupMenu() {
        let menu = NSMenu()
        
        let scanItem = NSMenuItem(title: "Scan for Buds", action: #selector(scanForBuds), keyEquivalent: "s")
        scanItem.target = self
        menu.addItem(scanItem)
        
        menu.addItem(NSMenuItem.separator())
        
        let quitItem = NSMenuItem(title: "Quit GalaxyAir", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
        
        statusItem.menu = menu
    }
    
    @objc private func scanForBuds() {
        bluetoothManager.startScanning()
    }
    
    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
