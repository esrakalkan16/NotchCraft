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

/// Settings > Layout: reorder/hide notch tabs and manage settings profiles.
struct LayoutSettingsView: View {
    @Default(.notchTabOrder) private var notchTabOrder
    @Default(.notchHiddenTabs) private var notchHiddenTabs
    @Default(.activeProfileID) private var activeProfileID
    @ObservedObject private var profileManager = ProfileManager.shared

    @State private var isSavingProfile = false
    @State private var newProfileName = ""
    @State private var renamingProfile: NotchProfile?
    @State private var renameText = ""
    @State private var profilePendingDeletion: NotchProfile?

    private static let tabRowHeight: CGFloat = 34
    private static let defaultProfileIcon = "person.crop.circle"

    private func highlightID(_ title: String) -> String {
        // Matches SettingsTab.layout.highlightID(for:) in SettingsView.swift.
        "layout-\(title)"
    }

    /// Every tab kind in the saved order, including hidden ones.
    private var orderedTabs: [NotchTabKind] {
        NotchLayout.arrange(NotchTabKind.allCases, order: notchTabOrder, hidden: [])
    }

    private var visibleTabCount: Int {
        NotchTabKind.allCases.filter { !notchHiddenTabs.contains($0.rawValue) }.count
    }

    var body: some View {
        Form {
            tabsSection
            profilesSection
        }
        .navigationTitle("Layout")
        .sheet(isPresented: $isSavingProfile) {
            saveProfileSheet
        }
        .alert("Rename Profile", isPresented: isRenamingBinding, presenting: renamingProfile) { profile in
            TextField("Profile name", text: $renameText)
            Button("Rename") {
                let name = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty {
                    profileManager.rename(profile.id, to: name)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog(
            "Delete profile?",
            isPresented: isDeletingBinding,
            titleVisibility: .visible,
            presenting: profilePendingDeletion
        ) { profile in
            Button("Delete", role: .destructive) {
                profileManager.delete(profile.id)
            }
            Button("Cancel", role: .cancel) {}
        } message: { profile in
            Text("\"\(profile.name)\" will be removed. Your current settings stay unchanged.")
        }
    }

    // MARK: - Tabs

    private var tabsSection: some View {
        Section {
            List {
                ForEach(orderedTabs, id: \.self) { kind in
                    tabRow(kind)
                        .frame(height: Self.tabRowHeight - 8)
                }
                .onMove(perform: moveTabs)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .scrollDisabled(true)
            .frame(height: CGFloat(NotchTabKind.allCases.count) * Self.tabRowHeight)
            .settingsHighlight(id: highlightID("Notch tab order"))

            Button("Reset order") {
                notchTabOrder = []
                notchHiddenTabs = []
            }
            .disabled(notchTabOrder.isEmpty && notchHiddenTabs.isEmpty)
        } header: {
            Text("Tabs")
        } footer: {
            Text("Drag tabs to change their order in the notch. Hidden tabs stay off even when their feature is enabled. At least one tab always stays visible.")
                .foregroundStyle(.secondary)
        }
    }

    private func tabRow(_ kind: NotchTabKind) -> some View {
        let isHidden = notchHiddenTabs.contains(kind.rawValue)
        let canHide = visibleTabCount > 1

        return HStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "line.3.horizontal")
                    .foregroundStyle(.tertiary)
                Image(systemName: kind.icon)
                    .frame(width: 20)
                Text(kind.title)
            }
            .opacity(isHidden ? 0.45 : 1)

            Spacer()

            Button {
                toggleHidden(kind)
            } label: {
                Image(systemName: isHidden ? "eye.slash" : "eye")
                    .foregroundStyle(isHidden ? HierarchicalShapeStyle.secondary : HierarchicalShapeStyle.primary)
            }
            .buttonStyle(.borderless)
            .disabled(!isHidden && !canHide)
            .help(isHidden ? String(localized: "Show tab") : String(localized: "Hide tab"))
        }
        .contentShape(Rectangle())
    }

    private func moveTabs(from source: IndexSet, to destination: Int) {
        var tabs = orderedTabs
        tabs.move(fromOffsets: source, toOffset: destination)
        notchTabOrder = tabs.map(\.rawValue)
    }

    private func toggleHidden(_ kind: NotchTabKind) {
        if let index = notchHiddenTabs.firstIndex(of: kind.rawValue) {
            notchHiddenTabs.remove(at: index)
        } else {
            // The last visible tab cannot be hidden.
            guard visibleTabCount > 1 else { return }
            notchHiddenTabs.append(kind.rawValue)
        }
    }

    // MARK: - Profiles

    private var profilesSection: some View {
        Section {
            if profileManager.profiles.isEmpty {
                Text("No profiles yet. Save your current settings as a profile to switch between setups quickly.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(profileManager.profiles) { profile in
                    profileRow(profile)
                }
            }

            Button("Save current as profile…") {
                newProfileName = ""
                isSavingProfile = true
            }
            .settingsHighlight(id: highlightID("Profiles"))
        } header: {
            Text("Profiles")
        } footer: {
            Text("Profiles store your tab layout, idle animations and feature toggles. You can also switch profiles from the menu bar.")
                .foregroundStyle(.secondary)
        }
    }

    private func profileRow(_ profile: NotchProfile) -> some View {
        let isActive = activeProfileID == profile.id.uuidString

        return HStack(spacing: 10) {
            Image(systemName: profile.icon)
                .frame(width: 20)
            Text(profile.name)
            if isActive {
                Image(systemName: "checkmark")
                    .foregroundStyle(Color.accentColor)
                    .help(String(localized: "Active profile"))
            }

            Spacer()

            Button("Apply") {
                profileManager.apply(profile.id)
            }

            Menu {
                Button("Update with current settings") {
                    profileManager.update(profile.id)
                }
                Button("Rename…") {
                    renameText = profile.name
                    renamingProfile = profile
                }
                Divider()
                Button("Delete…", role: .destructive) {
                    profilePendingDeletion = profile
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    private var saveProfileSheet: some View {
        let trimmedName = newProfileName.trimmingCharacters(in: .whitespacesAndNewlines)

        return VStack(alignment: .leading, spacing: 12) {
            Text("Save Profile")
                .font(.headline)
            Text("The current tab layout, idle animations and feature toggles will be saved.")
                .font(.callout)
                .foregroundStyle(.secondary)
            TextField("Profile name", text: $newProfileName)
                .textFieldStyle(.roundedBorder)
                .onSubmit(saveNewProfile)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) {
                    isSavingProfile = false
                }
                .keyboardShortcut(.cancelAction)
                Button("Save") {
                    saveNewProfile()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(trimmedName.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 340)
    }

    private func saveNewProfile() {
        let name = newProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        profileManager.saveCurrent(name: name, icon: Self.defaultProfileIcon)
        isSavingProfile = false
    }

    private var isRenamingBinding: Binding<Bool> {
        Binding(
            get: { renamingProfile != nil },
            set: { if !$0 { renamingProfile = nil } }
        )
    }

    private var isDeletingBinding: Binding<Bool> {
        Binding(
            get: { profilePendingDeletion != nil },
            set: { if !$0 { profilePendingDeletion = nil } }
        )
    }
}
