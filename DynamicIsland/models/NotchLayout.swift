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

/// System tabs that can be reordered or hidden in the notch.
enum NotchTabKind: String, CaseIterable, Codable {
    case home, shelf, timer, stats, usage, notes, terminal

    var title: String {
        switch self {
        case .home: return String(localized: "Home")
        case .shelf: return String(localized: "Shelf")
        case .timer: return String(localized: "Timer")
        case .stats: return String(localized: "Stats")
        case .usage: return String(localized: "Usage")
        case .notes: return String(localized: "Notes")
        case .terminal: return String(localized: "Terminal")
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .shelf: return "tray.fill"
        case .timer: return "timer"
        case .stats: return "chart.xyaxis.line"
        case .usage: return "chart.bar.doc.horizontal"
        case .notes: return "note.text"
        case .terminal: return "apple.terminal"
        }
    }
}

extension Defaults.Keys {
    static let notchTabOrder = Key<[String]>("notchTabOrder", default: [])
    static let notchHiddenTabs = Key<[String]>("notchHiddenTabs", default: [])
}

enum NotchLayout {
    /// Orders `available` by the saved `order`, then removes `hidden` tabs.
    /// Unknown or unavailable ids in `order` are skipped; available tabs missing
    /// from `order` are appended in their original order. If hiding would leave
    /// nothing, hiding is ignored and `available` is returned.
    static func arrange(_ available: [NotchTabKind], order: [String], hidden: [String]) -> [NotchTabKind] {
        var result: [NotchTabKind] = []
        for id in order {
            guard let kind = NotchTabKind(rawValue: id),
                  available.contains(kind),
                  !result.contains(kind) else { continue }
            result.append(kind)
        }
        for kind in available where !result.contains(kind) {
            result.append(kind)
        }
        let hiddenSet = Set(hidden)
        let visible = result.filter { !hiddenSet.contains($0.rawValue) }
        return visible.isEmpty ? available : visible
    }

    #if DEBUG
    static func selfTest() {
        let available: [NotchTabKind] = [.home, .shelf, .stats]
        assert(arrange(available, order: [], hidden: []) == available)
        assert(arrange(available, order: ["stats", "home"], hidden: []) == [.stats, .home, .shelf])
        assert(arrange(available, order: ["foo", "stats"], hidden: []) == [.stats, .home, .shelf])
        assert(arrange(available, order: [], hidden: ["shelf"]) == [.home, .stats])
        assert(arrange(available, order: [], hidden: ["home", "shelf", "stats"]) == available)
    }
    #endif
}
