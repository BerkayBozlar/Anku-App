# 9. hafta — Teslim ve test

İki dersin planında Berkay'ın teslim işleri backend, migration, Swagger ve README'dir. Mobil paket ve sunum Yiğithan'ın görevidir. Son cihaz kontrolü, demo ve teslim iki kişiyle yapılır.

## Kurulum ve demo verisi

[README'deki yerel kurulum](../README.md#yerel-çalıştırma) adımlarını izleyin. Şemanın son migration'ı `20261228200900_AddClubFollowersAndNotifications`; 9. haftada yeni şema değişikliği yoktur. 6. haftadan geçişte konum, başvuru, takip ve bildirim migration'ları sırasıyla uygulanır. `dotnet ef database update` ikinci çalıştırmada yeni işlem yapmamalı, `dotnet ef migrations has-pending-model-changes` bekleyen model değişikliği olmadığını söylemelidir.

| Hesap | Rol | Yerel parola ayarı |
| --- | --- | --- |
| `admin@ankuapp.test` | Yönetici | `Seed:AdminPassword` |
| `kulup@ankuapp.test` | Kulüp yetkilisi | `Seed:ClubPassword` |
| `ogrenci@ankuapp.test` | Öğrenci | `Seed:StudentPassword` |

Temiz bir demo veritabanında `--seed-demo` iki kulüp, altı etkinlik ve iki temsili etkinlik konumu hazırlar. Tandoğan haritasındaki gerçek koordinatlar migration ile gelir. Mevcut demo kayıtlarının tarihleri korunur. Yaklaşan örnekler geçmişte kaldıysa portalda **[Demo] Teknoloji Topluluğu** için gelecekteki bir tarihe yeni, yayındaki bir etkinlik ekleyin. Portal ve mobil denemelerinde kişisel belge yerine küçük bir örnek PDF kullanın.

Duyuru ve menü için yönetici portalında **Şimdi yenile** düğmesi bulunur. Akademik takvimi Swagger'dan `POST /api/academic-calendar/refresh` ile yenileyebilirsiniz. Yemek olmayan günler boş görünür. Kaynak cevap vermezse son başarılı kayıt korunur; açık bir demo ortamında gerekirse temsili olduğu belirtilen bir kayıt ekleyin.

## Swagger ve portal

1. [Swagger'ı açın](http://localhost:5080/swagger/index.html). **Auth → POST /api/auth/login** ile demo öğrenci hesabından giriş yapın. Yanıttaki `accessToken` değerini **Authorize** alanına olduğu gibi yapıştırın.
2. **GET /api/events** çağrısında `200` ve bir liste göreceksiniz. Yetkilendirmeyi kaldırıp aynı çağrıyı yapınca `401` beklenir. Öğrenci oturumuyla etkinlik ekleme `403` döner. Yönetici veya ilgili kulüp yetkilisiyle başarılı kayıt `201` döner.
3. Öğrenci ilgili etkinliğe başvurduktan sonra `PUT /api/events/{eventId}/participation/document` işleminde **Choose File** ile küçük PDF seçip gönderin. Başarılı yanıt `204` ve boş gövdedir.
4. [Portala girin](http://localhost:5025). Kulüp yetkilisi kendi etkinliğinin **Başvurular** sayfasını açabilmeli, belgeyi indirebilmeli ve karar verebilmelidir. Öğrenci portal yönetimine girememelidir. Yöneticiyle etkinlik düzenleme formunda Tandoğan konumu seçip kaydedin.
5. Portalda **Etkinlikler**, etkinlik formu ve **Başvurular** ekranını yaklaşık **390 px** ve **1280 px** genişlikte açın. Menü, form alanları ve işlem düğmeleri her iki boyutta da kullanılabilir olmalıdır.

## Mobil kabul kontrolü

Android emülatörü veya telefonda aşağıdaki akışları öğrenciyle deneyin. En az bir dar ve bir geniş ekran boyutu kullanın. Mobil ve portalı karşılaştırırken ikisini aynı API'ye bağlayın.

| Modül | Kontrol |
| --- | --- |
| Kampüs haritası | Tandoğan işaretleri, bina arama, 2B/3B geçişi, konum izni ve yürüyüş rotası |
| Ders ve sınav programı | İki program türünde galeriden seçme, tam ekranda yakınlaştırma, yeniden açınca görünme, değiştirme ve silme |
| Duyurular ve bildirimler | Duyuru ayrıntısı ve kaynak bağlantısı; ana sayfa zilinde yeni içerik ve okundu durumu |
| Kulüpler ve etkinlikler | Takip et → portalda yeni etkinliği yayımla → öğrenciyle bildirimden aç → başvur ve belge yükle → portalda onayla → mobilde sonucu gör |
| Yemekhane | Hafta geçişi, gün başlıkları, menü ve boş gün görünümü |
| Akademik takvim | Dönem filtresi, kaynak PDF ve birkaç dakika sonrasına kurulan yerel hatırlatıcı |
| Not hesaplayıcı | Vize %40 ve 50, final %60, hedef 60 için gereken final 66,67; hedef 90 için ulaşılamaz uyarısı |

## Otomatik kontroller

Depo kökünden, API ve portal açıkken çalıştırın. Bağlantı adresleri farklıysa betiklere `-ApiBaseUrl` ve gerektiğinde `-PortalBaseUrl` verin.

```powershell
dotnet build AnkuApp.slnx
dotnet test backend/AnkuApp.Api.Tests
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/Test-Week4Integration.ps1 -CheckDemoData
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/Test-Week5Integration.ps1 -PortalBaseUrl http://localhost:5025
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/Test-Week6Integration.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/Test-Week7Integration.ps1 -PortalBaseUrl http://localhost:5025
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/Test-Week8Integration.ps1 -PortalBaseUrl http://localhost:5025
cd mobile
flutter analyze
flutter test
```

`-CheckDemoData`, yeni hazırlanmış demo kayıtlarının yaklaşan ve geçmiş tarihlerini doğrular. 5. ve 6. hafta betiklerinin `-CheckSources` seçeneği resmî internet kaynaklarını da dener. 8. haftada `-CreateStudents` eklenirse eşzamanlı başvuru ve giriş kilidi test edilir; kalıcı deneme hesapları oluşturduğu için bu seçeneği yalnız atılabilir veritabanında kullanın.

9. hafta doğrulamasında boş PostgreSQL kurulumu, tekrarlı migration ve 6. hafta şemasından mevcut etkinlik, kulüp ve konum korunarak yükseltme geçti. İkinci demo hazırlığında yeni kayıt oluşmadı. Derleme, 114 backend testi, Flutter analizi, 174 mobil test ve 201 API/portal entegrasyon kontrolü başarılı oldu. Canlı takvim ve yemekhane kaynakları çalıştı. Duyuru RSS kaynağı zaman aşımına uğradığı için duyuru yenilemesinin canlı başarı senaryosu doğrulanamadı. Duyuru API ve portal akışları, elle giriş ve okuma dahil, test edildi.
