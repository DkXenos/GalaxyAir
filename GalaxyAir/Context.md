# Project: GalaxyAir (macOS Bluetooth Bridge)

## 1. Purpose
The goal is to create a macOS utility that "bridges" the gap between Samsung Galaxy Buds 3 Pro and the macOS ecosystem. By using a pair of fake AirPods as a "signal source," the app will detect when the user toggles ANC/Transparency in the native macOS AirPods menu and forward those commands to the real Galaxy Buds 3 Pro.

## 2. The Problem
* **Hardware Mismatch:** Galaxy Buds 3 Pro are not natively supported by macOS for quick-toggle features (ANC, Battery Widget, Spatial Audio Menu).
* **Spoofing Logic:** Fake AirPods (clones) are detected by macOS as genuine AirPods Pro (Model A2084, Firmware 2B588) but their physical ANC is non-functional.
* **Current Blocker:** The project is struggling with the initial SwiftUI `MenuBarExtra` setup and the transition to a stable `NSStatusItem` (AppKit) background agent architecture.

## 3. Tech Stack
* **Language:** Swift 5.x
* **Frameworks:** * `CoreBluetooth` (For sniffing packets from the fake AirPods).
    * `AppKit` / `NSStatusItem` (For the Menu Bar interface).
    * `SwiftUI` (For the app lifecycle).
* **Tools:** * `Xcode` (Primary IDE).
    * `PacketLogger` (For identifying Bluetooth hex triggers).
    * `GalaxyBudsClient` CLI (The backend bridge to control the real Samsung hardware).

## 4. Requirements & Environment
* **OS:** macOS 13.0 (Ventura) or newer.
* **Hardware:** MacBook Pro (M3 Chip).
* **App Type:** "Agent" / Background Utility (`LSUIElement = YES`).
* **Permissions:** Must have `NSBluetoothAlwaysUsageDescription` in Info.plist.

## 5. The End Goal
1.  **Background Operation:** The app stays hidden in the menu bar with a headphone icon.
2.  **Packet Sniffing:** The app monitors the Bluetooth stream for a specific "Manufacturer Specific" data change from the fake AirPods (indicating an ANC toggle).
3.  **Command Execution:** Upon detecting the toggle, the app runs a shell command (`Process()`) to trigger the corresponding state on the Galaxy Buds 3 Pro via the `galaxybudsclient` CLI.
4.  **Virtualization:** (Future Phase) Advertise a virtual AirPods BLE identity to remove the need for physical fake AirPods.
