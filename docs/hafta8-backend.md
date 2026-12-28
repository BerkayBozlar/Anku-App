# 8. hafta — Etkinlik başvuruları ve güvenlik

Öğrencinin etkinliğe başvurması, kulüp yetkilisinin portalda karar vermesi ve güvenlik düzeltmeleri. Kulüp takibi, mobil başvuru ekranları ve bildirimler mobil tarafın görevidir. İstek/yanıt örnekleri [API sözleşmesinin](api-sozlesmesi.md) 8. hafta bölümündedir.

## Kurallar

- Başvuru `Pending` (bekliyor) başlar. Kulüp yetkilisi veya yönetici `Approved` ya da `Rejected` yapar; öğrenci geri çekerse `Cancelled` olur.
- Bekleyen ve onaylanan başvurular kontenjanda yer tutar. Reddedilen veya geri çekilen başvurunun yeri boşalır.
- Geri çeken öğrenci yeniden başvurabilir, reddedilen başvuramaz.
- Yalnız yayındaki ve tarihi geçmemiş etkinlikte başvuru yapılır, karar verilir ve belge değiştirilir.
- Kontenjan dolu yerin altına düşürülemez. Bekleyen veya onaylanan başvurusu olan etkinlik silinemez (409). Geri çekilen ve reddedilen başvurular etkinlikle birlikte silinir.
- Aynı etkinliğe eşzamanlı istekler etkinlik satırı kilitlenerek sıraya girer; kontenjan aşılmaz.

## Belgeler

Öğrenci başvurusu beklerken tek bir PDF, JPG veya PNG (en fazla 5 MB) ekleyebilir. Uzantı ile dosyanın ilk baytları birlikte denetlenir; bu bir virüs taraması değildir.

Dosyalar varsayılan olarak `backend/AnkuApp.Api/App_Data/participation-documents` klasöründe rastgele adla durur. Klasör git dışındadır ve web'den doğrudan açılamaz. Yeri `Participation:DocumentsPath` ayarıyla değişir. Belgeyi yalnız başvuran öğrenci, etkinliğin kulüp yetkilisi ve yönetici indirebilir. Veritabanı yedeği bu klasörü içermez.

## Portal

Etkinlik listesindeki ve ayrıntısındaki **Başvurular** düğmesi `/Events/Participants/{id}` sayfasını açar: durum süzgeci, dolu yer, not, belge indirme, onay ve ret.

## Güvenlik kontrolü

| Konu | Sonuç |
|---|---|
| Kulüp yetkilisi başka kulüplerin taslaklarını görebiliyordu | Düzeltildi; taslağı yalnız yönetici ve o kulübün yetkilisi görür |
| Girişte hatalı deneme sınırı yoktu | 5 hatalı denemede hesap 5 dakika kilitlenir, API 429 döner |
| Şablondan kalan `/weatherforecast` girişsiz açıktı | Kaldırıldı |
| `Microsoft.AspNetCore.Identity.EntityFrameworkCore` 10.0.3 (CVE-2026-136581) | 10.0.16'ya yükseltildi |
| Depoda gizli bilgi | Bağlantı dizesi, JWT anahtarı veya parola bulunmadı; hepsi user-secrets'ta |
| Portal formları | Bütün POST işlemleri antiforgery belirteci ister |

Aynı açık ASP.NET Core çalışma zamanını da etkiler. Her geliştirici .NET 10.0.16 veya sonrasını kurmalıdır; `dotnet --list-runtimes` kurulu sürümü gösterir.

## Kurulum

```powershell
dotnet tool restore
dotnet ef database update --project backend/AnkuApp.Api -- --environment Development
dotnet run --project backend/AnkuApp.Api --launch-profile http
```

Çalışan API varsa önce kapatılmalıdır. `AddEventParticipants` migration'ı yalnız yeni tablo ekler; geri alınırsa başvurular silinir.

## Mobil ekranlar için notlar

- Etkinlik ayrıntısında `GET /api/events/{id}/participation` yeterlidir: `canApply` düğmeyi açar, `message` kapalı olma nedenidir, `application` öğrencinin başvurusudur.
- 409 yanıtındaki `message` kullanıcıya olduğu gibi gösterilebilir.
- Belge `multipart/form-data` içinde `file` alanıyla, başvurudan sonra ayrı istekle gönderilir. PDF de seçilebilsin diye `file_picker` kullanılır.
- Giriş kilidi 429 döner; mobil giriş ekranı yanıttaki `message` metnini gösterir.

## Doğrulama

```powershell
dotnet test backend/AnkuApp.Api.Tests
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/Test-Week8Integration.ps1 -PortalBaseUrl http://localhost:5025
```

`-CreateStudents` eşzamanlı başvuruyu ve giriş kilidini de dener. Silinemeyen öğrenci hesapları açtığı için yalnız geçici bir veritabanında kullanılmalıdır.

28 Aralık 2026 sonuçları: 114 birim testi ve `-CreateStudents` ile portal dahil 36 entegrasyon kontrolü başarılı (kulüp takibi ve bildirimler eklenince 49). Önceki haftaların 45, 35, 36 ve 27 kontrolü de geçti; resmî kaynaklara bağlanan `-CheckSources` kontrolleri çalıştırılmadı. Migration geçici bir veritabanında uygulandı, geri alındı ve yeniden uygulandı.
