/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * Originally from boring.notch project
 * Modified and adapted for Atoll (DynamicIsland)
 * Modified for NotchCraft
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
import Defaults

@MainActor
final class ProfileManager: ObservableObject {
    static let shared = ProfileManager()

    /// Raw UserDefaults keys captured by a profile.
    static let profileKeys: [String] = [
        "notchTabOrder", "notchHiddenTabs",
        "selectedIdleAnimation", "idleAnimationWhenCharging",
        "idleAnimationWhenLowBattery", "idleAnimationAtNight",
        "enableTimerFeature", "enableStatsFeature", "enableColorPickerFeature",
        "enableLLMUsageFeature", "enableNotes", "enableClipboardManager",
        "enableTerminalFeature", "dynamicShelf", "showCalendar", "showMirror",
        "showStandardMediaControls", "enableMinimalisticUI",
        "enableBatteryActivityMonitoring"
    ]

    @Published private(set) var profiles: [NotchProfile]

    private init() {
        profiles = Defaults[.notchProfiles]
    }

    var activeProfile: NotchProfile? {
        guard let idString = Defaults[.activeProfileID],
              let id = UUID(uuidString: idString) else { return nil }
        return profiles.first { $0.id == id }
    }

    // MARK: - Mutations

    @discardableResult
    func saveCurrent(name: String, icon: String) -> NotchProfile {
        let profile = NotchProfile(name: name, icon: icon, values: Self.captureCurrentValues())
        profiles.append(profile)
        persist()
        Defaults[.activeProfileID] = profile.id.uuidString
        return profile
    }

    func update(_ id: UUID) {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[index].values = Self.captureCurrentValues()
        persist()
        Defaults[.activeProfileID] = id.uuidString
    }

    func apply(_ id: UUID) {
        guard let profile = profiles.first(where: { $0.id == id }) else { return }
        let defaults = UserDefaults.standard
        for key in Self.profileKeys {
            if let data = profile.values[key] {
                guard let value = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) else {
                    continue // undecodable value: skip this key
                }
                defaults.set(value, forKey: key)
            } else {
                defaults.removeObject(forKey: key) // not in profile: back to default
            }
        }
        Defaults[.activeProfileID] = id.uuidString
    }

    func rename(_ id: UUID, to name: String) {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[index].name = name
        persist()
    }

    func delete(_ id: UUID) {
        profiles.removeAll { $0.id == id }
        persist()
        if Defaults[.activeProfileID] == id.uuidString {
            Defaults[.activeProfileID] = nil
        }
    }

    // MARK: - Helpers

    private func persist() {
        Defaults[.notchProfiles] = profiles
    }

    private static func captureCurrentValues() -> [String: Data] {
        var result: [String: Data] = [:]
        for key in profileKeys {
            guard let object = UserDefaults.standard.object(forKey: key),
                  PropertyListSerialization.propertyList(object, isValidFor: .binary),
                  let data = try? PropertyListSerialization.data(fromPropertyList: object, format: .binary, options: 0)
            else { continue }
            result[key] = data
        }
        return result
    }

    #if DEBUG
    static func selfTest() {
        func roundTrip(_ value: Any) -> Any? {
            guard let data = try? PropertyListSerialization.data(fromPropertyList: value, format: .binary, options: 0) else { return nil }
            return try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        }
        assert((roundTrip(true) as? Bool) == true, "Bool plist round trip failed")
        assert((roundTrip(["a", "b"]) as? [String]) == ["a", "b"], "[String] plist round trip failed")
        let bytes = Data([0, 1, 2, 255])
        assert((roundTrip(bytes) as? Data) == bytes, "Data plist round trip failed")
    }
    #endif
}
