/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * Originally from boring.notch project
 * Modified and adapted for Atoll (DynamicIsland)
 * See NOTICE for details.
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

import Foundation
import IOKit.ps

/// Manages and monitors battery status changes on the device
/// - Note: This class uses the IOKit framework to monitor battery status
final class BatteryActivityManager {

    static let shared = BatteryActivityManager()

    private var onEvent: ((BatteryEvent) -> Void)?
    private var batterySource: CFRunLoopSource?
    private var lowPowerObserver: NSObjectProtocol?
    private var monitoringSession: UUID?
    private var previousBatteryInfo: BatteryInfo?
    private var notificationQueue: [BatteryEvent] = []
    private var isProcessingNotifications = false

    enum BatteryEvent {
        case powerSourceChanged(isPluggedIn: Bool)
        case batteryLevelChanged(level: Float)
        case lowPowerModeChanged(isEnabled: Bool)
        case isChargingChanged(isCharging: Bool)
        case timeToFullChargeChanged(time: Int)
        case maxCapacityChanged(capacity: Float)
    }

    enum BatteryError: Error {
        case powerSourceUnavailable
        case batteryInfoUnavailable(String)
        case batteryParameterMissing(String)
    }

    private let defaultBatteryInfo = BatteryInfo(
        isPluggedIn: false,
        isCharging: false,
        currentCapacity: 0,
        maxCapacity: 0,
        isInLowPowerMode: false,
        timeToFullCharge: 0
    )

    private init() {}

    /// Registers both sources on the main thread and returns a snapshot without emitting events.
    func startMonitoring(onEvent: @escaping (BatteryEvent) -> Void) -> BatteryInfo? {
        precondition(Thread.isMainThread)
        guard monitoringSession == nil else { return nil }

        guard let powerSource = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let manager = Unmanaged<BatteryActivityManager>.fromOpaque(context).takeUnretainedValue()
            manager.notifyBatteryChanges()
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue() else {
            Logger.log("Failed to create the battery activity run loop source", category: .error)
            return nil
        }

        let session = UUID()
        self.onEvent = onEvent
        monitoringSession = session
        batterySource = powerSource
        CFRunLoopAddSource(CFRunLoopGetMain(), powerSource, .defaultMode)

        lowPowerObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.monitoringSession == session else { return }
            self.notifyBatteryChanges()
        }
        let snapshot = currentBatteryInfo()
        previousBatteryInfo = snapshot
        Logger.log("Started battery activity monitoring", category: .lifecycle)
        return snapshot
    }

    func stopMonitoring() {
        precondition(Thread.isMainThread)
        guard monitoringSession != nil else { return }

        monitoringSession = nil
        if let powerSource = batterySource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), powerSource, .defaultMode)
            CFRunLoopSourceInvalidate(powerSource)
            batterySource = nil
        }
        if let observer = lowPowerObserver {
            NotificationCenter.default.removeObserver(observer)
            lowPowerObserver = nil
        }

        onEvent = nil
        previousBatteryInfo = nil
        notificationQueue.removeAll()
        isProcessingNotifications = false
        Logger.log("Stopped battery activity monitoring", category: .lifecycle)
    }

    /// Checks for changes in a property and notifies observers
    private func checkAndNotify<T: Equatable>(
        previous: T, 
        current: T, 
        eventGenerator: (T) -> BatteryEvent
    ) {
        if previous != current {
            enqueueNotification(eventGenerator(current))
        }
    }
    
    /// Notifies the observers of battery changes
    /// Checks for changes in battery status and notifies observers
    private func notifyBatteryChanges() {
        guard monitoringSession != nil, let previousInfo = previousBatteryInfo else { return }
        let batteryInfo = currentBatteryInfo()
        previousBatteryInfo = batteryInfo

        checkAndNotify(
            previous: previousInfo.isPluggedIn,
            current: batteryInfo.isPluggedIn,
            eventGenerator: { .powerSourceChanged(isPluggedIn: $0) }
        )

        checkAndNotify(
            previous: previousInfo.currentCapacity,
            current: batteryInfo.currentCapacity,
            eventGenerator: { .batteryLevelChanged(level: $0) }
        )

        checkAndNotify(
            previous: previousInfo.isCharging,
            current: batteryInfo.isCharging,
            eventGenerator: { .isChargingChanged(isCharging: $0) }
        )

        checkAndNotify(
            previous: previousInfo.isInLowPowerMode,
            current: batteryInfo.isInLowPowerMode,
            eventGenerator: { .lowPowerModeChanged(isEnabled: $0) }
        )

        checkAndNotify(
            previous: previousInfo.timeToFullCharge,
            current: batteryInfo.timeToFullCharge,
            eventGenerator: { .timeToFullChargeChanged(time: $0) }
        )

        checkAndNotify(
            previous: previousInfo.maxCapacity,
            current: batteryInfo.maxCapacity,
            eventGenerator: { .maxCapacityChanged(capacity: $0) }
        )
    }

    /// Enqueues a notification to be processed
    /// - Parameter event: The battery event
    private func enqueueNotification(_ event: BatteryEvent) {
        notificationQueue.append(event)
        processNextNotification()
    }
    
    /// Processes one queued event at a time while its monitoring session remains active.
    private func processNextNotification() {
        guard let session = monitoringSession, !isProcessingNotifications, !notificationQueue.isEmpty else { return }
        isProcessingNotifications = true

        let event = notificationQueue.removeFirst()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self, self.monitoringSession == session else { return }
            self.onEvent?(event)
            guard self.monitoringSession == session else { return }
            self.isProcessingNotifications = false
            self.processNextNotification()
        }
    }

    /// Get the current battery information
    /// - Returns: The current battery information
    func currentBatteryInfo() -> BatteryInfo {
        do {
            // Get power source information
            guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else {
                throw BatteryError.powerSourceUnavailable
            }
            
            guard let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
                !sources.isEmpty else {
                throw BatteryError.batteryInfoUnavailable("No power sources available")
            }
            
            let source = sources.first!
            
            guard let description = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
                throw BatteryError.batteryInfoUnavailable("Could not get power source description")
            }
            
            // Extract required battery parameters with error handling
            guard let currentCapacity = description[kIOPSCurrentCapacityKey] as? Float else {
                throw BatteryError.batteryParameterMissing("Current capacity")
            }
            
            guard let maxCapacity = description[kIOPSMaxCapacityKey] as? Float else {
                throw BatteryError.batteryParameterMissing("Max capacity")
            }
            
            guard let isCharging = description["Is Charging"] as? Bool else {
                throw BatteryError.batteryParameterMissing("Charging state")
            }
            
            guard let powerSource = description[kIOPSPowerSourceStateKey] as? String else {
                throw BatteryError.batteryParameterMissing("Power source state")
            }
            
            // Create battery info with the extracted parameters
            var batteryInfo = BatteryInfo(
                isPluggedIn: powerSource == kIOPSACPowerValue,
                isCharging: isCharging,
                currentCapacity: currentCapacity,
                maxCapacity: maxCapacity,
                isInLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled,
                timeToFullCharge: 0
            )
            
            // Optional parameters
            if let timeToFullCharge = description[kIOPSTimeToFullChargeKey] as? Int {
                batteryInfo.timeToFullCharge = timeToFullCharge
            }
            
            return batteryInfo
            
        } catch BatteryError.powerSourceUnavailable {
            print("⚠️ Error: Power source information unavailable")
            return defaultBatteryInfo
        } catch BatteryError.batteryInfoUnavailable(let reason) {
            print("⚠️ Error: Battery information unavailable - \(reason)")
            return defaultBatteryInfo
        } catch BatteryError.batteryParameterMissing(let parameter) {
            print("⚠️ Error: Battery parameter missing - \(parameter)")
            return defaultBatteryInfo
        } catch {
            print("⚠️ Error: Unexpected error getting battery info - \(error.localizedDescription)")
            return defaultBatteryInfo
        }
    }
    
    /// Determines if the device has a battery
    /// - Returns: True if the computer has a battery, false otherwhise
    func hasBattery() -> Bool {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return false }
        guard let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else { return false }
        return !sources.isEmpty
    }
    
}

/// Struct to hold battery information
struct BatteryInfo {
    var isPluggedIn: Bool
    var isCharging: Bool
    var currentCapacity: Float
    var maxCapacity: Float
    var isInLowPowerMode: Bool
    var timeToFullCharge: Int
}
