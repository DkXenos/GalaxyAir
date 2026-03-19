//
//  GalaxyAirApp.swift
//  GalaxyAir
//
//  Created by Jason TIo on 19/03/26.
//

import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    var menuBarController: MenuBarController?
    var bluetoothManager = BluetoothManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBarController = MenuBarController(bluetoothManager: bluetoothManager)
    }
}

@main
struct GalaxyAirApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
