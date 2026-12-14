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

import Defaults
import SwiftUI

/// "Profile" submenu for the menu bar extra: one item per saved profile,
/// the active one checked.
struct ProfileMenu: View {
    @ObservedObject private var profileManager = ProfileManager.shared
    @Default(.activeProfileID) private var activeProfileID

    var body: some View {
        Menu("Profile") {
            if profileManager.profiles.isEmpty {
                Button("No profiles") {}
                    .disabled(true)
            } else {
                ForEach(profileManager.profiles) { profile in
                    Toggle(isOn: Binding(
                        get: { activeProfileID == profile.id.uuidString },
                        set: { _ in profileManager.apply(profile.id) }
                    )) {
                        Text(profile.name)
                    }
                }
            }
        }
    }
}
