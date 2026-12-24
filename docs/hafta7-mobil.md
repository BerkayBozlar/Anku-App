# 7. hafta — Harita ve not hesaplayıcı (mobil)

Konum verisi ve API için [7. hafta backend rehberine](hafta7-backend.md) bakın. Haritadaki işaretlerin görünmesi için o rehberdeki migration uygulanmış ve API açık olmalıdır.

## Kampüs haritası

- **İşaretler:** `GET /api/campus-locations` ile gelir; türe göre renk ve simge alır, üstteki düğmelerle süzülür. Bina adları yaklaştıkça görünür. Koordinatı olmayan eski demo kayıtları gösterilmez.
- **3B görünüm:** Harita eğik açılır ve binalar yükseltilmiş görünür; kampüs binaları turuncudur. `2B`/`3B` düğmesi düz haritaya geçirir.
- **Arama:** Ad, tür ve bina açıklamasında arar; büyük/küçük harf ve Türkçe harf farkı gözetmez (`kutuphane`, `astronomi`).
- **GPS:** `geolocator` kullanılır. İzin yalnız konum düğmesine veya "Yol tarifi"ne basınca istenir. Konum sunucuya gönderilmez. Başka sekmeye geçince veya uygulama arka plandayken GPS kapanır. Google'ın "Konum doğruluğu" önerisi reddedilirse telefonun kendi GPS'i kullanılır.
- **Yol tarifi:** En kısa yürüyüş yolu, uzaklık ve yaklaşık süre (dakikada 80 m) gösterilir; kullanıcı yürüdükçe güncellenir. Yolda merdiven varsa belirtilir. Kampüs çevresinin dışındaki kullanıcıya düz çizgi ve kuş uçuşu uzaklık gösterilir.

Rota harici servis kullanmadan cihazda hesaplanır. Yol ağı `mobile/assets/map/walkways.json` dosyasındadır ve OpenStreetMap verisinden `mobile/tool/build_walkways.dart` ile üretilir; sorgu ve komut dosyanın başında yazar.

3B binalar da OpenStreetMap bina sınırlarından `mobile/tool/build_buildings.dart` ile üretilir (`mobile/assets/map/buildings.json`, 846 bina). OSM'de yalnız 10 binanın kat veya yükseklik bilgisi vardır; diğerlerinin yüksekliği taban alanına göre tahminidir (çoğu 4 kat). Google Maps/Earth görüntüsü kullanılmaz.

**Sınırlar:** Adım adım sesli yönlendirme yoktur. Hedef, binanın kapısı değil orta noktasıdır. Nizamiye kapıları OSM'de araçlara özel göründüğü için yaya geçişine açık olduklarının yerinde kontrol edilmesi gerekir. Harita görüntüsü için internet gerekir.

## Not hesaplayıcı

- Sınırsız değerlendirme kalemi; her birinde ad, ağırlık ve not. Virgül ve nokta kabul edilir.
- Final dahil ağırlıkların toplamı 100 olmadan sonuç verilmez.
- Hedef ders notu için finalden gereken en düşük not hesaplanır ve hedefin altında kalmamak için iki basamağa yukarı yuvarlanır.
- Finalden 100 alınsa bile hedef tutmuyorsa uyarı ve ulaşılabilecek en yüksek not gösterilir.
- Final barajı girilirse gereken not barajın altına inmez; final notu barajın altındaysa ortalama yetse de uyarı çıkar.
- Girilenler yalnız cihazda saklanır.

Örnek: vize %40 ve 50, final %60, hedef 60 ise finalden en az **66,67** gerekir; hedef 90 yapılırsa ulaşılamaz (en fazla 80).

## Emülatörde deneme

```powershell
flutter run
adb emu geo fix 32.83256 39.93406
```

İkinci komut emülatörün konumunu Dögol Caddesi'ndeki girişe taşır (önce boylam, sonra enlem). GPS yaklaşık 5 saniyede bir güncellenir.

## Doğrulama

`mobile` klasöründe `flutter analyze` ve `flutter test`. Rota testi, hazır 22 konumun hepsine gerçek yol ağında yol bulunduğunu da kontrol eder. 24 Aralık 2026'da Android emülatöründe 3B/düz görünüm, işaretler, arama, izin akışı, rota, varış, kampüs dışı durumu, sekme değişiminde GPS'in kapanması ve not hesabının yeniden açılışta korunması denendi; gerçek telefonda kampüste deneme yapılmadı.
