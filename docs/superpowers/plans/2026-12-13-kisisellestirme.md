# NotchCraft Kişiselleştirme Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Çentik sekmelerini sıralanabilir/gizlenebilir yapmak, ayar profilleri eklemek ve boşta karakterini duruma göre değiştirmek.

**Architecture:** Her özellik kendi yeni dosyasında `extension Defaults.Keys` ile anahtarlarını tanımlar (Constants.swift'e dokunulmaz). Profiller beyaz listedeki UserDefaults anahtarlarının ham değerlerini saklar. Karar mantığı saf fonksiyonlarda, görünümler bu fonksiyonları çağırır.

**Tech Stack:** Swift 5, SwiftUI, AppKit, Defaults (sindresorhus), Lottie. Xcode 16 senkron klasörler.

**Spec:** `docs/superpowers/specs/2026-12-13-kisisellestirme-design.md`

## Global Constraints
- Repo kökü: `~/Desktop/PROJELER/NotchCraft`, dal `feature/kisisellestirme`. Kaynaklar `DynamicIsland/` altında.
- Yeni dosyaya projeye ekleme gerekmez (senkron klasör). `project.pbxproj` düzenlenmez.
- `Constants.swift`, `Localizable.xcstrings` düzenlenmez (yerelleştirme son görevde).
- Görünür metinler `String(localized: "...")` / `Text("...")` İngilizce anahtarla.
- Yeni dosyalara mevcut GPL başlık yorumu eklenir (Atoll başlığı + "Modified for NotchCraft").
- Ayarı hiç değiştirmemiş kullanıcıda çentik bugünkü gibi davranır.
- Birim test hedefi yok: doğrulama = Xcode derlemesi + görevdeki elle kontrol listesi. Saf fonksiyonlar `#if DEBUG` altında `static func selfTest()` içinde `assert` ile kontrol edilir ve uygulama açılışında DEBUG'da bir kez çağrılır.
- Alt ajanlar commit atmaz; orkestra şefi görev sonunda commit atar.

## Review Focus
1. Kayıtlı sırada artık var olmayan ya da yeni eklenmiş bir sekme: bilinmeyen kimlik atlanır, yeni sekme sona eklenir.
2. Tüm sekmeler gizlenirse: gizleme yok sayılır, en az bir sekme kalır (seçim geçerliliği bozulmamalı).
3. Profil uygulanırken kayıtlı değer çözülemiyorsa ya da anahtar silinmişse: o anahtar atlanır, uygulama çökmez.
4. Durum karakteri olarak seçilen animasyon sonradan silinmişse: normal karaktere düşülür.
5. Pil olmayan Mac (masaüstü): şarj/düşük pil durumları hiç tetiklenmez.

---

### Task 1: Sekme düzeni modeli ve çentikte uygulanması
**Files:** Create `DynamicIsland/models/NotchLayout.swift`; Modify `DynamicIsland/components/Tabs/TabSelectionView.swift`
**Interfaces — Produces:**
- `enum NotchTabKind: String, CaseIterable, Codable { case home, shelf, timer, stats, usage, notes, terminal }` + `var title: String`, `var icon: String` (TabSelectionView'deki mevcut simgeler).
- `extension Defaults.Keys { static let notchTabOrder = Key<[String]>("notchTabOrder", default: []); static let notchHiddenTabs = Key<[String]>("notchHiddenTabs", default: []) }`
- `enum NotchLayout { static func arrange(_ available: [NotchTabKind], order: [String], hidden: [String]) -> [NotchTabKind] }`
- [ ] `arrange` kuralları: önce `order`'daki bilinen ve mevcut olanlar o sırayla, sonra `available`'da kalanlar orijinal sırayla; `hidden` çıkarılır; sonuç boşsa `available` döner.
- [ ] `selfTest()`: boş order → available aynen; order ["stats","home"] + available [home,shelf,stats] → [stats,home,shelf]; bilinmeyen "foo" atlanır; hepsi gizli → available.
- [ ] `TabSelectionView.tabs`: sistem sekmelerini kurarken her birine `NotchTabKind` ata (Notes/Clipboard sekmesi `.notes`), `@Default(.notchTabOrder)`/`@Default(.notchHiddenTabs)` ile `arrange` uygula; eklenti sekmeleri sona.
- [ ] Elle kontrol: ayar yokken sıra değişmez.

### Task 2: Profil çekirdeği
**Files:** Create `DynamicIsland/models/NotchProfile.swift`, `DynamicIsland/managers/ProfileManager.swift`
**Interfaces — Produces:**
- `struct NotchProfile: Codable, Identifiable, Hashable, Defaults.Serializable { var id: UUID; var name: String; var icon: String; var values: [String: Data] }`
- `extension Defaults.Keys { static let notchProfiles = Key<[NotchProfile]>("notchProfiles", default: []); static let activeProfileID = Key<String?>("activeProfileID", default: nil) }`
- `@MainActor final class ProfileManager: ObservableObject { static let shared; static let profileKeys: [String]; @Published private(set) var profiles: [NotchProfile]; func saveCurrent(name: String, icon: String) -> NotchProfile; func update(_ id: UUID); func apply(_ id: UUID); func rename(_ id: UUID, to: String); func delete(_ id: UUID); var activeProfile: NotchProfile? }`
- [ ] `profileKeys`: notchTabOrder, notchHiddenTabs, selectedIdleAnimation, idleAnimationWhenCharging, idleAnimationWhenLowBattery, idleAnimationAtNight, enableTimerFeature, enableStatsFeature, enableColorPickerFeature, enableLLMUsageFeature, enableNotes, enableClipboardManager, enableTerminalFeature, dynamicShelf, showCalendar, showMirror, showStandardMediaControls, enableMinimalisticUI, enableBatteryActivityMonitoring. Ham dizgileri Constants.swift'teki `Key(...)` adlarıyla doğrula; bulunmayanı listeden çıkar.
- [ ] Kaydetme: her anahtar için `UserDefaults.standard.object(forKey:)` → `PropertyListSerialization.data(fromPropertyList:format:.binary)`; nil değer saklanmaz. Uygulama: çözülen değer `set`, profilde olmayan anahtar `removeObject` (varsayılana döner), çözülemeyen atlanır. `activeProfileID` güncellenir.
- [ ] `selfTest()`: plist gidiş-dönüş (Bool, [String], Data) eşitliği.

### Task 3: Karakter tepkileri
**Files:** Create `DynamicIsland/models/CharacterReactions.swift`; Modify `DynamicIsland/components/IdleAnimationView.swift`, `DynamicIsland/components/Settings/IdleAnimationsSettingsSection.swift`
**Interfaces — Produces:**
- `extension Defaults.Keys { static let idleAnimationWhenCharging = Key<CustomIdleAnimation?>("idleAnimationWhenCharging", default: nil); static let idleAnimationWhenLowBattery = Key<CustomIdleAnimation?>("idleAnimationWhenLowBattery", default: nil); static let idleAnimationAtNight = Key<CustomIdleAnimation?>("idleAnimationAtNight", default: nil) }`
- `enum CharacterMood { case normal, charging, lowBattery, night }`
- `enum CharacterReactions { static func mood(isPluggedIn: Bool, batteryLevel: Float, lowThreshold: Float, hasBattery: Bool, hour: Int) -> CharacterMood; static func resolve(mood: CharacterMood, base: CustomIdleAnimation?, charging: CustomIdleAnimation?, lowBattery: CustomIdleAnimation?, night: CustomIdleAnimation?, available: [CustomIdleAnimation]) -> CustomIdleAnimation? }`
- [ ] Öncelik: pil yoksa yalnız normal/gece; şarja takılı > düşük pil (level <= eşik, takılı değil) > gece (hour >= 22 || hour < 7) > normal. Eşik: mevcut düşük pil eşiği anahtarı (Constants'ta ara), yoksa 20.
- [ ] `resolve`: seçili durum animasyonu nil ya da `available` içinde id'si yoksa `base`.
- [ ] `selfTest()` yukarıdaki kurallar ve Review Focus 4–5 için.
- [ ] `IdleAnimationView`: `BatteryStatusViewModel.shared` gözlenir, saat için dakikalık `TimelineView(.everyMinute)`; geçişte `.transition(.opacity)`.
- [ ] Ayarlar bölümüne "Reactions" alt başlığı: üç `Picker` ("While charging", "On low battery", "At night"), ilk seçenek "Same as default" (nil). Pil yoksa ilk iki gizli.

### Task 4: Düzen ayar sekmesi ve menü (Task 1, 2'ye bağlı)
**Files:** Create `DynamicIsland/components/Settings/LayoutSettingsView.swift`; Modify `DynamicIsland/components/Settings/SettingsView.swift`, `DynamicIsland/DynamicIslandApp.swift`
**Interfaces — Consumes:** Task 1 `NotchTabKind`, anahtarlar; Task 2 `ProfileManager`.
- [ ] `SettingsTab.layout` ekle: başlık "Layout", simge "rectangle.3.group", grup `.core`, sıra `appearance`'tan sonra; `SettingsForm(tab: .layout) { LayoutSettingsView() }`; arama girişleri "Notch tab order", "Profiles".
- [ ] "Tabs" bölümü: `List` + `ForEach` + `.onMove` ile `NotchTabKind` sıralama (kaydedilen = tam sıra), her satırda göz düğmesi `notchHiddenTabs`'ı değiştirir; son görünen gizlenemez. "Reset order" düğmesi iki anahtarı temizler.
- [ ] "Profiles" bölümü: liste (aktif olanda onay işareti), "Apply", "Update with current settings", yeniden adlandır, sil (onaylı); "Save current as profile…" ad soran sheet.
- [ ] `MenuBarExtra` içine "Profile" `Menu`: her profil için düğme (aktifte checkmark), profil yoksa devre dışı "No profiles".

### Task 5: Yerelleştirme, derleme, inceleme (orkestra şefi)
- [ ] Xcode'da derle (Cmd+B), hataları düzelt; DEBUG'da selfTest'leri `applicationDidFinishLaunching` başında çağır.
- [ ] Yeni İngilizce anahtarlar için `Localizable.xcstrings`'e `tr` karşılıkları.
- [ ] Tüm dal için bağımsız inceleme.
- [ ] Elle kontrol: sıralama, gizleme, profil kaydet/uygula, karakter tepkileri.
