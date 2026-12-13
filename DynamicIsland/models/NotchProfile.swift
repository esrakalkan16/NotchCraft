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

/// A saved snapshot of whitelisted settings. Values are binary-plist encoded raw UserDefaults values.
struct NotchProfile: Codable, Identifiable, Hashable, Defaults.Serializable {
    var id: UUID
    var name: String
    var icon: String
    var values: [String: Data]

    init(id: UUID = UUID(), name: String, icon: String, values: [String: Data] = [:]) {
        self.id = id
        self.name = name
        self.icon = icon
        self.values = values
    }
}

extension Defaults.Keys {
    static let notchProfiles = Key<[NotchProfile]>("notchProfiles", default: [])
    static let activeProfileID = Key<String?>("activeProfileID", default: nil)
}
