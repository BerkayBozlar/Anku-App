# 7. hafta — Kampüs konumları verisi ve API

Tandoğan haritasının bina ve tesis verisi, bunu sunan API ve portaldaki etkinlik formunda konum seçimi. Harita ekranı, GPS, yönlendirme ve not hesaplayıcı mobil tarafın görevidir. İstek/yanıt örnekleri [API sözleşmesinin](api-sozlesmesi.md) 7. hafta bölümündedir.

## Veri

`20261224162045_AddCampusLocationDetails` migration'ı 22 Tandoğan konumunu ekler; var olan konumlara dokunmaz. Liste [TandoganLocations.cs](../backend/AnkuApp.Api/Migrations/TandoganLocations.cs) dosyasındadır.

- **Koordinatlar:** 24 Aralık 2026'da OpenStreetMap'ten, [yerleşke sınırının](https://www.openstreetmap.org/way/473918543) içinden alındı. Binalarda bina çevresinin orta noktasıdır, giriş kapısı değildir. Her kaydın `sourceUrl` alanı OSM öğesini gösterir. Veri ODbL lisanslıdır; haritada "© OpenStreetMap katkıcıları" yazmalıdır.
- **Blok bilgileri:** Fen Fakültesi'nin [derslik listesi](https://www.science.ankara.edu.tr/derslikler/), Fizik Mühendisliği'nin [derslik yerleri](https://phys.eng.ankara.edu.tr/tr/derslik-yerleri/) (2016 tarihli) ve Astronomi Bölümü'nün iletişim sayfası.
- **Erişilebilirlik:** Yalnızca OSM'de açıkça yazan bilgi kullanıldı. 22 konumdan yalnız Merkez Kantin'in bilgisi var (`No`); diğerleri `Unknown`. Yerinde kontrol edildikçe yönetici API'siyle güncellenmelidir.

**Eksik:** Rektörlük binası OSM'de adlandırılmadığı için eklenmedi. Yeri doğrulanınca `POST /api/campus-locations` ile eklenebilir.

## Kurulum

```powershell
dotnet tool restore
dotnet ef database update --project backend/AnkuApp.Api -- --environment Development
dotnet run --project backend/AnkuApp.Api --launch-profile http
```

Çalışan API varsa önce kapatılmalıdır. Migration geri alınırsa bu konumlar silinir, onları kullanan etkinliklerin konumu boşalır.

## Harita ekranı için notlar

- Bütün konumlar tek çağrıda gelir: `GET /api/campus-locations`. Arama için `search`, süzme için `type` kullanılır.
- `latitude` veya `longitude` boş olan kayıtlar (eski demo konumları) haritada gösterilmemelidir.
- MapLibre'de `LatLng(latitude, longitude)`, GeoJSON'da ise `[longitude, latitude]` sırası kullanılır.

## Doğrulama

```powershell
dotnet test backend/AnkuApp.Api.Tests
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/Test-Week7Integration.ps1 -PortalBaseUrl http://localhost:5025
```

Script çalışırken API ve portal açık olmalıdır; `-PortalBaseUrl` verilmezse yalnız API denenir. Script yalnızca kendi oluşturduğu kayıtları siler.

24 Aralık 2026 sonuçları: 79 birim testi ve portal formu dahil 27 entegrasyon kontrolü başarılı. Önceki haftaların 45, 35 ve 36 kontrolü de geçti; 5. ve 6. hafta için resmî kaynaklara bağlanan `-CheckSources` kontrolleri bu turda çalıştırılmadı. Migration, içinde kayıt bulunan geçici bir veritabanında uygulandı, geri alındı ve yeniden uygulandı.
