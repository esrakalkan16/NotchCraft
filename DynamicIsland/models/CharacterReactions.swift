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

extension Defaults.Keys {
    static let idleAnimationWhenCharging = Key<CustomIdleAnimation?>("idleAnimationWhenCharging", default: nil)
    static let idleAnimationWhenLowBattery = Key<CustomIdleAnimation?>("idleAnimationWhenLowBattery", default: nil)
    static let idleAnimationAtNight = Key<CustomIdleAnimation?>("idleAnimationAtNight", default: nil)
}

enum CharacterMood {
    case normal, charging, lowBattery, night
}

enum CharacterReactions {
    /// batteryLevel and lowThreshold are percentages (0-100).
    static func mood(isPluggedIn: Bool, batteryLevel: Float, lowThreshold: Float, hasBattery: Bool, hour: Int) -> CharacterMood {
        if hasBattery {
            if isPluggedIn { return .charging }
            if batteryLevel <= lowThreshold { return .lowBattery }
        }
        if hour >= 22 || hour < 7 { return .night }
        return .normal
    }

    static func resolve(
        mood: CharacterMood,
        base: CustomIdleAnimation?,
        charging: CustomIdleAnimation?,
        lowBattery: CustomIdleAnimation?,
        night: CustomIdleAnimation?,
        available: [CustomIdleAnimation]
    ) -> CustomIdleAnimation? {
        let candidate: CustomIdleAnimation?
        switch mood {
        case .normal: candidate = nil
        case .charging: candidate = charging
        case .lowBattery: candidate = lowBattery
        case .night: candidate = night
        }
        // Look up the live element by id so edited animations don't leave stale copies.
        guard let cand = candidate, let live = available.first(where: { $0.id == cand.id }) else { return base }
        return live
    }

    #if DEBUG
    static func selfTest() {
        // Priority
        assert(mood(isPluggedIn: true, batteryLevel: 5, lowThreshold: 20, hasBattery: true, hour: 23) == .charging)
        assert(mood(isPluggedIn: false, batteryLevel: 20, lowThreshold: 20, hasBattery: true, hour: 23) == .lowBattery)
        assert(mood(isPluggedIn: false, batteryLevel: 21, lowThreshold: 20, hasBattery: true, hour: 23) == .night)
        assert(mood(isPluggedIn: false, batteryLevel: 80, lowThreshold: 20, hasBattery: true, hour: 12) == .normal)
        // Night boundaries
        assert(mood(isPluggedIn: false, batteryLevel: 80, lowThreshold: 20, hasBattery: true, hour: 22) == .night)
        assert(mood(isPluggedIn: false, batteryLevel: 80, lowThreshold: 20, hasBattery: true, hour: 6) == .night)
        assert(mood(isPluggedIn: false, batteryLevel: 80, lowThreshold: 20, hasBattery: true, hour: 7) == .normal)
        assert(mood(isPluggedIn: false, batteryLevel: 80, lowThreshold: 20, hasBattery: true, hour: 21) == .normal)
        // No battery (Review Focus 5): never charging / lowBattery
        assert(mood(isPluggedIn: true, batteryLevel: 0, lowThreshold: 20, hasBattery: false, hour: 12) == .normal)
        assert(mood(isPluggedIn: false, batteryLevel: 0, lowThreshold: 20, hasBattery: false, hour: 12) == .normal)
        assert(mood(isPluggedIn: true, batteryLevel: 0, lowThreshold: 20, hasBattery: false, hour: 23) == .night)

        // resolve (Review Focus 4)
        let a = CustomIdleAnimation(name: "A", source: .lottieURL(URL(string: "https://example.com/a.json")!))
        let b = CustomIdleAnimation(name: "B", source: .lottieURL(URL(string: "https://example.com/b.json")!))
        let gone = CustomIdleAnimation(name: "Gone", source: .lottieURL(URL(string: "https://example.com/g.json")!))
        let avail = [a, b]
        assert(resolve(mood: .normal, base: a, charging: b, lowBattery: b, night: b, available: avail) == a)
        assert(resolve(mood: .charging, base: a, charging: b, lowBattery: nil, night: nil, available: avail) == b)
        var staleB = b
        staleB.name = "B-old"
        assert(resolve(mood: .charging, base: a, charging: staleB, lowBattery: nil, night: nil, available: avail)?.name == "B")
        assert(resolve(mood: .lowBattery, base: a, charging: b, lowBattery: nil, night: nil, available: avail) == a)
        assert(resolve(mood: .night, base: a, charging: nil, lowBattery: nil, night: gone, available: avail) == a)
        assert(resolve(mood: .night, base: nil, charging: nil, lowBattery: nil, night: gone, available: avail) == nil)
    }
    #endif
}
