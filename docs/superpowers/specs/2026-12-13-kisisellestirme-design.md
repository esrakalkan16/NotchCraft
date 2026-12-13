# NotchCraft Kişiselleştirme Tasarımı

## Amaç
NotchCraft'ı tek tek aç/kapa düğmelerinin ötesinde kullanıcının kendine göre şekillendirebildiği bir uygulamaya çevirmek: çentikte ne görüneceği, hangi sırayla görüneceği, farklı durumlar için farklı düzenler ve duruma tepki veren animasyonlu karakterler.

## Hedefler
1. **Düzen (sekme sıralama):** Ayarlarda yeni "Düzen" sekmesi. Çentikteki sekmeler (Home, Shelf, Timer, Stats, Usage, Notes, Terminal) sürükle-bırak ile sıralanır, gizlenebilir.
2. **Profiller:** Seçili ayarların anlık görüntüsü bir profil olarak kaydedilir (ör. Ders, Staj, Odak). Menü çubuğundan ve Ayarlar > Düzen'den profil değiştirilir.
3. **Animasyonlu karakterler:** Var olan Lottie boşta animasyonları (IdleAnimationManager, çentik boştayken ContentView.DynamicIslandFaceAnimation içinde görünür) duruma tepki verir: şarja takılı, pil düşük, gece (22:00–06:59). Her durum için ayrı karakter seçilebilir (seçilmezse normal karakter); seçim profillere dahildir. Müzik durumu dahil değil çünkü müzik çalarken karakter zaten görünmüyor.

## Hedef dışı
- Yeni karakter çizimi (kullanıcı zaten Lottie dosyası içe aktarabiliyor).
- Eklenti (extension) sekmelerinin sıralanması: sona eklenmeye devam eder.
- Profiller arası otomatik geçiş (saate/uygulamaya göre) — sonraki adım.

## Anti-hedefler
- Ayarı olmayan mevcut kullanıcının çentiği değişmemeli (varsayılan sıra bugünkü sırayla aynı).
- Profil uygulamak ayarları bozmamalı; bilinmeyen anahtar atlanır.

## Yaklaşımlar
- **A. Genel anahtar listesi (seçilen):** Profil = beyaz listedeki Defaults anahtarlarının UserDefaults ham değerleri. Yeni ayar eklendikçe listeye bir satır yeterli. Defaults yayıncıları KVO ile değişikliği algılar.
- B. Her ayar için tipli profil struct'ı: güvenli ama her ayar için elle kod, bakım yükü yüksek.
- C. Tüm UserDefaults domain'ini kaydetmek: basit ama pencere konumu, önbellek gibi istenmeyen şeyleri de taşır.

## Bileşenler ve dosya sahipliği
- `models/NotchLayout.swift`: `NotchTabKind` (sıralanabilir sekme kimlikleri), `Defaults.Keys.notchTabOrder: [String]`, `notchHiddenTabs: [String]`, yardımcı `orderedKinds(available:)`.
- `components/Tabs/TabSelectionView.swift`: sekmeleri kurduktan sonra düzene göre sırala ve gizlenenleri çıkar.
- `models/Profile.swift`, `managers/ProfileManager.swift`: `NotchProfile` (id, ad, simge, `[String: Data]` plist ile kodlanmış değerler), `Defaults.Keys.notchProfiles`, `activeProfileID`; kaydet / uygula / sil / yeniden adlandır.
- `components/Settings/LayoutSettingsView.swift` + `SettingsView.swift`'te yeni `.layout` sekmesi: sürükle-bırak liste (`List` + `.onMove`), göz simgesiyle gizle, profil bölümü.
- Menü çubuğu menüsü: "Profil" alt menüsü.
- `models/CharacterReactions.swift`, `IdleAnimationView` değişikliği: `idleAnimationWhenCharging`, `idleAnimationWhenLowBattery`, `idleAnimationAtNight` anahtarları; görünüm duruma göre animasyon seçer. Ayar: `IdleAnimationsSettingsSection`'a durum seçicileri.

## Kısıtlar
- Swift/macOS; derleme kullanıcının Mac'inde Xcode ile.
- Xcode 16 senkron klasörler: yeni dosyalar otomatik projeye girer.
- Arayüz metinleri `String(localized:)`, Localizable.xcstrings'e TR karşılık.

## Uygulayıcıya kalanlar
Simge seçimleri, liste görünüm detayları, varsayılan profil adları.
