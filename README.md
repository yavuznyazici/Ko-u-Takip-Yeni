# Koşu Takip

Android öncelikli, Türkçe, çevrimdışı çalışan kişisel koşu ve aktivite takip uygulaması.

## Özellikler
- 15.12.2026 başlangıçlı 90 günlük koşu-yürüme başlangıç planı; 90. günden sonra da süresiz adaptif plan.
- Profil: yaş, cinsiyet, boy, kilo, isteğe bağlı hedef kilo ve günlük adım.
- Günlük hazırlık kontrolü ve antrenman sonrası zorluk/ağrı/enerji değerlendirmesi.
- Son antrenmanlara, ara süresine ve kullanıcı beyanlarına dayalı açıklanabilir adaptif planlama.
- Koşu/yürüyüş interval zamanlayıcısı. Alarm modunda her interval bitişinde kullanıcı OK demeden sonraki interval başlamaz.
- Yerel kayıtlar, takvim, geçmiş, özet istatistikleri, kilo geçmişi ve rozetler.
- Günlük hatırlatma bildirimi (varsayılan 19:00), ayarlardan saat ve bildirim tercihi.
- Verileri JSON olarak dışa aktarma (uygulama paylaşım/çıktı ekranı üzerinden).

## Teknoloji
- Flutter / Dart
- `shared_preferences` ile cihaz üzerinde JSON tabanlı yerel saklama
- `flutter_local_notifications` ile yerel hatırlatma
- İnternet veya kullanıcı hesabı zorunlu değildir.

## Başlatma
Flutter stable kurulu olmalıdır.

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## Android APK
```bash
flutter build apk --release
```
APK: `build/app/outputs/flutter-apk/app-release.apk`

## GitHub Actions
`main` veya `master` dalına gönderim yapıldığında ya da Actions > Build Android APK > Run workflow seçildiğinde analiz, test ve release APK adımları çalışır. APK, workflow Artifact olarak yüklenir.

## Bildirim ve alarm sınırlamaları
- Android 13+ bildirim izni gerekir.
- Pil optimizasyonu, üretici yazılımı, tam ekran bildirim ve arka plan kısıtları bildirim/alarm davranışını etkileyebilir.
- Uygulama içindeki interval zamanlayıcısı uygulama açıkken ve ekran açıkken çalışır. Uygulama arka plana atıldığında kalan süre sistem saatine göre hesaplanır; fakat süreç kapatılırsa alarmın her cihazda kesin çalışacağı garanti edilmez. Gerçek cihaz testi gerekir.
- Alarm modunda interval bitince bir sonraki interval yalnızca büyük OK / Devam Et düğmesine basıldığında başlar.

## Veri ve gizlilik
Profil, antrenman, hazırlık, kilo ve ayar verileri varsayılan olarak cihazda saklanır. Uygulama bunları sunucuya göndermez. Ayarlardan JSON dışa aktarma ve tüm verileri silme seçenekleri bulunur.

## Sağlık notu
Uygulama tıbbi cihaz veya sağlık profesyoneli yerine geçmez. Şiddetli, yeni başlayan, artan veya devam eden ağrıda egzersizi durdurup sağlık profesyoneline danışın. Göğüs ağrısı, bayılma veya ciddi nefes darlığında acil tıbbi yardım alın.
