AnküApp API Sözleşmesi
Durum: 7. hafta kampüs konumları API'siyle güncellenmiştir (24 Aralık 2026).
Kapsam: ASP.NET Core Web API ile Flutter ve MVC istemcilerinin veri alışverişi.
Kimlik doğrulama, sağlık kontrolü, kulüpler ve etkinlikler bölümleri uygulanmış uç noktaları anlatır. API/MVC entegrasyon kontrolü ve demo verisi için docs/demo-hafta4.md belgesini kullanın.
Temel adresler ve ortak kurallar
- API'nin mevcut yerel çalıştırma adresi: http://localhost:5080
- API ile aynı bilgisayarda çalışan standart Android emülatörünün ana makine adresi: http://10.0.2.2:5080
- Bu adresler geliştirme ortamı içindir; Yiğithan'ın başka bir bilgisayarından 10.0.2.2 ile Berkay'ın bilgisayarına erişilemez. Diğer bilgisayarda API'yi ayrı çalıştırmak veya erişilebilir bir ağ adresi yapılandırmak gerekir.
- İstek/yanıt gövdelerinde temel içerik türü: application/json (hata gövdelerinde farklı içerik türleri görülebilir).
- Tarih ve saatler: ISO 8601; üretilen JWT bitiş zamanı UTC'dir (örnek: 2026-11-01T20:00:00Z).
- JSON özellik adları camelCase biçimindedir.
- Gerçek Identity rol adları, Türkçe karakter ve boşluklar korunarak, Yönetici, Kulüp Yetkilisi, Öğrenci biçimindedir. Mobil tarafta karşılaştırma yaparken bu değerler kullanılmalıdır.
Kimlik doğrulaması gerektiren isteklerde:
Authorization: Bearer <accessToken>
Yerel Android HTTP çağrılarında emülatörün ağ izinleri / cleartext HTTP politikası ayrıca yapılandırılabilir. Dağıtım ortamında HTTPS kullanılmalıdır.
Hata yanıtları (mevcut uygulama)
Önemli: İlk taslakta tüm hataların ProblemDetails döndüreceği varsayılmıştı. Mevcut AuthController henüz ortak bir hata formatı uygulamıyor. İstemci bu nedenle yalnızca tek bir hata gövdesine güvenmemelidir.
Durum	Şu anki davranış
Eksik / geçersiz RegisterRequest veya LoginRequest alanları	400 Bad Request – [ApiController] model doğrulaması; tipik olarak ValidationProblemDetails ve errors alanı
Zaten kayıtlı e-posta (register)	400 Bad Request – "Bu e-posta zaten kayıtlı." mesajı; henüz 409 değil
Identity parola kuralları vb. (register)	400 Bad Request – Identity hata nesneleri dizisi (code, description)
Hatalı e-posta/şifre (login)	401 Unauthorized – { "message": "E-posta veya şifre hatalı." }
Geçerli JWT olmadan korumalı endpoint	401 Unauthorized
JWT geçerli fakat rol / yetki yetersiz	403 Forbidden
Kayıttan sonra rol ataması başarısız	500 Internal Server Error – "Rol atanamadı."


Eksik veya geçersiz alanların hata gövdesine örnek (alan isimleri doğrulanan isteğe bağlıdır):
{
  "type": "https://tools.ietf.org/html/rfc9110#section-15.5.1",
  "title": "One or more validation errors occurred.",
  "status": 400,
  "errors": {
    "Email": ["The Email field is required."]
  }
}
Bu örnek, doğrulama hatasının biçimini gösterir; type, metin ve alan adları çalışma ortamına / doğrulamaya göre farklı olabilir. İlerleyen aşamada ortak hata biçimi standartlaştırılabilir.

Sağlık kontrolü — UYGULANDI
GET /api/health
API'nin çalıştığını doğrular. JWT gerektirmez.

Başarılı yanıt — 200 OK:
{
  "status": "ok",
  "application": "AnkuApp.Api"
}
Kimlik doğrulama — UYGULANDI
POST /api/auth/register
Yeni kullanıcı oluşturur. Dışarıdan kayıt olan herkes Öğrenci rolünü alır; istekte yönetici veya kulüp yetkilisi rolü seçilemez.

İstek:
{
  "fullName": "Örnek Öğrenci",
  "email": "ogrenci.test@example.com",
  "password": "Test1234!"
}
Başarılı yanıt — 201 Created (gerçek alan adları):
{
  "message": "Kullanıcı oluşturuldu.",
  "userId": "8c781f34-6a32-4ddb-b72d-62f68c17b964",
  "role": "Öğrenci"
}
Notlar:
- fullName, email, password gereklidir; e-posta biçimi doğrulanır.
- Parola en az 8 karakter olmalı ve mevcut Identity ayarlarına uygun büyük/küçük harf, rakam, özel karakter kurallarını sağlamalıdır.
- Kullanıcı AspNetUsers, rol ilişkisi AspNetUserRoles içine yazılır; parola düz metin saklanmaz.
- Başarılı kayıt JWT döndürmez. Giriş için ayrıca /api/auth/login çağrılmalıdır.
- Aynı e-posta tekrar kullanılırsa mevcut kod 400 verir; bu aşamada 409 Conflict beklenmemelidir.
POST /api/auth/login
Kullanıcıyı e-posta ve parola ile doğrular, rol bilgisi içeren 2 saat geçerli JWT üretir.

İstek:
{
  "email": "ogrenci.test@example.com",
  "password": "Test1234!"
}
Başarılı yanıt — 200 OK (örnek değerler):
{
  "accessToken": "eyJhbGciOiJIUzI1NiIs...",
  "expiresAt": "2026-11-01T20:00:00Z",
  "user": {
    "id": "8c781f34-6a32-4ddb-b72d-62f68c17b964",
    "fullName": "Örnek Öğrenci",
    "email": "ogrenci.test@example.com",
    "roles": ["Öğrenci"]
  }
}
Kritik: user.role adlı tekil alan yoktur; Flutter ve MVC istemcileri user.roles dizisini okumalıdır. Yetkilendirme sadece istemcideki yönlendirmeye bırakılmamalı, API'de de [Authorize] / rol kontrolleriyle korunmalıdır.

Hatalar: eksik/geçersiz alanlarda 400; yanlış e-posta veya parolada 401.
GET /api/auth/me
Zorunlu JWT: Authorization: Bearer <accessToken>.

Başarılı yanıt — 200 OK:
{
  "userId": "8c781f34-6a32-4ddb-b72d-62f68c17b964",
  "email": "ogrenci.test@example.com",
  "roles": ["Öğrenci"]
}
Geçerli token olmadan istek 401 Unauthorized döner. Bu endpoint'te fullName bulunmaz.
Geliştirme ortamı test hesapları
- admin@ankuapp.test: Yönetici
- kulup@ankuapp.test: Kulüp Yetkilisi
- ogrenci@ankuapp.test: Öğrenci
Üç hesap yalnızca geliştirme ortamında ilgili parola ayarları mevcutsa seed işlemiyle oluşturulur. Şifreleri yerel User Secrets içinde Seed:AdminPassword, Seed:ClubPassword ve Seed:StudentPassword olarak saklanır; GitHub'a, belgeye veya koda yazılmamalıdır. Girişleri normal /api/auth/login üzerinden yapılır. Mevcut hesapların parolaları seed sırasında değiştirilmez.

Entegrasyon: MVC portalı API'nin login ucundan JWT alıp cookie oturumu oluşturur; sonraki API istekleri bu JWT ile gider. Öğrenci portal yönetimine giremez. Flutter JWT'yi flutter_secure_storage içinde saklar. Üç rolün API/MVC akışı scripts/Test-Week4Integration.ps1 ile doğrulanır.
Kulüpler — UYGULANDI (3. hafta)
Tüm uç noktalar JWT ister. MVC portalının kulüp yönetimi ve etkinlik formlarındaki kulüp seçimi bu uç noktaları kullanır.

Yetkilendirme kuralları:
- Giriş yapmış her kullanıcı: Kulüp listesini ve ayrıntısını görüntüler.
- Kulüp Yetkilisi: Yalnızca yetkilisi olduğu kulübün adını, açıklamasını ve sosyal medya bağlantısını günceller; yetkili kullanıcıyı değiştiremez.
- Yönetici: Kulüp ekler, günceller, siler ve kulübe yetkili atar.
GET /api/clubs
Kulüpleri ada göre sıralı listeler. mine=true verilirse yalnızca giriş yapan kullanıcının yetkilisi olduğu kulüpler döner.

Örnek istek:
GET /api/clubs?mine=true
Başarılı yanıt - 200 OK:
[
  {
    "id": 12,
    "name": "Müzik Topluluğu",
    "description": "Öğrenci müzik topluluğu.",
    "socialMediaUrl": "https://instagram.com/ornek",
    "authorizedUserName": "Test Kulüp Yetkilisi",
    "authorizedUserEmail": "kulup@ankuapp.test"
  }
]
authorizedUserEmail yalnızca Yönetici'ye döner; diğer rollerde null'dır. Yetkili atanmamışsa authorizedUserName ve authorizedUserEmail null'dır.
GET /api/clubs/{id}
Tek kulübün bilgisini aynı biçimde döndürür. Kulüp yoksa 404 Not Found.
POST /api/clubs
Yalnızca Yönetici. Yeni kulüp oluşturur.

İstek:
{
  "name": "Müzik Topluluğu",
  "description": "Öğrenci müzik topluluğu.",
  "socialMediaUrl": "https://instagram.com/ornek",
  "authorizedUserEmail": "kulup@ankuapp.test"
}
Başarılı yanıt: 201 Created, gövdede GET /api/clubs/{id} biçimindeki kulüp.

Doğrulamalar:
- name zorunludur, en fazla 100 karakterdir ve başka bir kulüple aynı olamaz (büyük/küçük harf duyarsız).
- description en fazla 2000 karakterdir; socialMediaUrl verilirse http veya https ile başlayan mutlak bir bağlantı olmalı (javascript: vb. reddedilir), en fazla 300 karakterdir. Boş metin "yok" sayılır.
- authorizedUserEmail isteğe bağlıdır; verilirse kayıtlı ve Kulüp Yetkilisi rolünde bir kullanıcıya ait olmalıdır. Boş/null verilirse kulübün yetkilisi kaldırılır.
- Hatalar 400 ValidationProblemDetails olarak, errors içinde alan adıyla (Name, SocialMediaUrl, AuthorizedUserEmail) döner.
PUT /api/clubs/{id}
Yönetici veya kulübün kendi Kulüp Yetkilisi. İstek gövdesi POST ile aynıdır; Kulüp Yetkilisi gönderdiğinde authorizedUserEmail yok sayılır.

Başarılı yanıt: 204 No Content. Hatalar: 400 doğrulama, 403 başka kulübü güncelleme, 404 kulüp yok.
DELETE /api/clubs/{id}
Yalnızca Yönetici. Başarılı yanıt: 204 No Content.

Hatalar:
- 404 Not Found: Kulüp bulunamadı.
- 409 Conflict: Kulübe bağlı kayıtlar (ör. etkinlikler) olduğu için silinemiyor - { "message": "Kulübe bağlı kayıtlar olduğu için silinemiyor." }. Bunun için Events → Clubs yabancı anahtarı silmede Restrict olmalıdır; Cascade olursa kulüple birlikte etkinlikleri de silinir.
Etkinlikler — UYGULANDI
Etkinlik durumları Draft, Published ve Cancelled değerlerinden biridir.

Yetkilendirme kuralları:
- Öğrenci: Etkinlik listesini ve ayrıntısını görüntüler.
- Kulüp Yetkilisi: Görüntüler; yalnızca yetkilisi olduğu kulübün etkinliklerini oluşturur, günceller ve siler.
- Yönetici: Tüm etkinliklerde görüntüleme ve yönetim işlemlerini yapar.
- Flutter'daki ilk yönetim arayüzü yalnızca Yönetici rolüne açılır. Kulüp yetkilisinin yönetim akışı MVC portalında sunulur.
GET /api/events
Etkinlikleri filtreli ve sayfalı olarak listeler.

Örnek istek:
GET /api/events?page=1&pageSize=20&search=konser&clubId=12&from=2026-11-01T00:00:00Z

Sorgu parametreleri (hepsi isteğe bağlı):
- page (varsayılan 1, en az 1), pageSize (varsayılan 20, 1–100). Hesaplanan sayfa başlangıcı int.MaxValue değerini aşarsa 400 döner.
- search: Başlıkta büyük/küçük harf duyarsız arama.
- clubId: Yalnızca bu kulübün etkinlikleri.
- from: eventDate >= from (UTC). Yaklaşan etkinlikler için from=şimdi.
- to: eventDate < to (UTC). Geçmiş etkinlikler için to=şimdi.
- order: asc (varsayılan, en yakın tarih önce) veya desc (en yeni tarih önce). Liste her zaman eventDate'e göre sıralanır; eşit tarihlerde id'ye göre.
- status: Draft, Published veya Cancelled (büyük/küçük harf duyarsız). Filtre toplam sayıya ve sayfalamaya da uygulanır. Geçersiz değer 400 döner.

Öğrenci rolünde taslak etkinlikler, filtre verilmese bile listeye ve toplam sayıya girmez. Taslak kimliğiyle ayrıntı istendiğinde 404 döner. Yönetici ve Kulüp Yetkilisi yönetim akışlarında taslakları görmeye devam eder.

Öğrenci Keşfet ekranı yaklaşan ve geçmiş listelerde `status=Published` gönderir. İptal edilen etkinlik yayındaki listeden çıkar; daha önce açılmış ayrıntı yenilenirse `Cancelled` durumu gösterilir.

Portal ve mobil yönetim ekranları "Yaklaşan" sekmesi için from=<şimdi>&order=asc, "Geçmiş" sekmesi için to=<şimdi>&order=desc gönderir.
Başarılı yanıt - 200 OK:
{
  "items": [
    {
      "id": 45,
      "clubId": 12,
      "clubName": "Müzik Topluluğu",
      "campusLocationId": 3,
      "title": "Kampüs Konseri",
      "description": "Öğrenci toplulukları konseri.",
      "eventDate": "2026-11-18T15:00:00Z",
      "capacity": 250,
      "status": "Published"
    }
  ],
  "page": 1,
  "pageSize": 20,
  "totalCount": 1
}
GET /api/events/{id}
Tek etkinliğin ayrıntısını döndürür.

Başarılı yanıt - 200 OK:
{
  "id": 45,
  "clubId": 12,
  "clubName": "Müzik Topluluğu",
  "campusLocationId": 3,
  "campusLocationName": "Tandoğan Yerleşkesi",
  "title": "Kampüs Konseri",
  "description": "Öğrenci toplulukları konseri.",
  "eventDate": "2026-11-18T15:00:00Z",
  "capacity": 250,
  "status": "Published"
}
Hata: Etkinlik yoksa veya öğrenci bir taslağı açmaya çalışıyorsa 404 Not Found.
POST /api/events
Yeni etkinlik oluşturur. Yönetici veya ilgili kulübün Kulüp Yetkilisi rolü gerekir.

İstek:
{
  "clubId": 12,
  "campusLocationId": 3,
  "title": "Kampüs Konseri",
  "description": "Öğrenci toplulukları konseri.",
  "eventDate": "2026-11-18T15:00:00Z",
  "capacity": 250,
  "status": "Published"
}
Başarılı yanıt - 201 Created:
{
  "id": 45,
  "clubId": 12,
  "campusLocationId": 3,
  "title": "Kampüs Konseri",
  "description": "Öğrenci toplulukları konseri.",
  "eventDate": "2026-11-18T15:00:00Z",
  "capacity": 250,
  "status": "Published"
}
Doğrulamalar:
- title zorunludur ve en fazla 200 karakterdir.
- eventDate gelecekte olmalıdır (UTC'ye dönüştürülerek saklanır). Geçmiş demo kayıtları yalnızca veri hazırlama komutuyla oluşturulur; normal POST/PUT geçmiş tarihi reddeder.
- capacity sıfırdan büyük olmalıdır.
- clubId mevcut olmalıdır.
- campusLocationId verildiyse mevcut olmalıdır.
PUT /api/events/{id}
Var olan etkinliği günceller. Yetkilendirme ve istek alanları POST /api/events ile aynıdır.

Başarılı yanıt: 204 No Content.

Hatalar:
- 400 Bad Request: Doğrulama hatası.
- 403 Forbidden: Kulüp yetkilisi başka kulübün etkinliğini değiştirmeye çalıştı.
- 404 Not Found: Etkinlik bulunamadı.
DELETE /api/events/{id}
Etkinliği siler. Yönetici veya ilgili kulübün Kulüp Yetkilisi rolü gerekir.

Başarılı yanıt: 204 No Content.

Hatalar:
- 403 Forbidden: Kullanıcının silme yetkisi yok.
- 404 Not Found: Etkinlik bulunamadı.
- 409 Conflict: Etkinliğin bekleyen veya onaylanan başvurusu var.
Uygulama ve entegrasyon sırası
1. 2. hafta — yapıldı: PostgreSQL/Identity, roller, register, login, me, JWT doğrulama ve temel yetki testleri.
2. 2–4. hafta — uygulandı: Flutter/MVC oturumları ve rol bazlı akışlar. Her geliştirici kendi veritabanı ve User Secrets ayarlarını yapmalıdır.
3. 3. hafta — uygulandı: Events modeli, Club-Events 1:N ilişkisi, DTO'lar, doğrulamalar, GET/POST/PUT/DELETE ve Development ortamında /swagger ile /openapi/v1.json.
4. 4. hafta — doğrulandı: Tekrar çalıştırılabilir --seed-demo komutu, JWT/Swagger, rol ve sahiplik sınırları, MVC/API veri paylaşımı, yayın görünürlüğü, saat dönüşümü ve doğrulama testleri. Demo verisi dahil 45 otomatik entegrasyon kontrolü.
Yeni endpoint veya yanıt biçimi eklendiğinde belge gerçek Controllers ve DTO koduyla birlikte güncellenmelidir.

## 5. hafta — Duyurular ve ortak öğle menüsü (uygulandı)

Bu bölüm `feature/week5-announcements-meals` branch'indedir. [Kurulum, kaynaklar ve test rehberi](hafta5-backend.md). Tüm uç noktalar JWT ister; okuma giriş yapan her role, yönetim ve yenileme yalnızca **Yönetici** rolüne açıktır. Öğrenci ve Kulüp Yetkilisi yazma/yenileme çağrılarında 403 alır.

### Duyurular

`GET /api/announcements?page=1&pageSize=20&search=duyuru`

Sayfa en az 1, pageSize 1–100. Büyük sayfa başlangıçları 400 ile reddedilir. Başlıkta büyük/küçük harf duyarsız arama yapılır. Sıralama yayın zamanı ve id azalan biçimdedir.

```json
{
  "items": [
    {
      "id": 1,
      "title": "Örnek duyuru",
      "summary": "HTML içermeyen düz metin özeti.",
      "sourceName": "Ankara Üniversitesi Öğrenci İşleri",
      "sourceUrl": "https://oidb.ankara.edu.tr/duyurular/",
      "uniqueKey": "<64-karakter-SHA256>",
      "publishedAt": "2026-11-05T10:00:00Z",
      "retrievedAt": "2026-11-05T12:00:00Z",
      "isManual": false
    }
  ],
  "page": 1,
  "pageSize": 20,
  "totalCount": 1
}
```

`GET /api/announcements/{id}` aynı öğe biçimini döndürür; kayıt yoksa 404.

`POST /api/announcements` yönetici elle girişi, `PUT /api/announcements/{id}` yönetici düzenlemesidir:

```json
{
  "title": "Örnek elle duyuru",
  "summary": "İsteğe bağlı düz metin özet.",
  "sourceName": "Ankara Üniversitesi Öğrenci İşleri",
  "sourceUrl": "https://oidb.ankara.edu.tr/duyurular/",
  "publishedAt": "2026-11-05T10:00:00Z"
}
```

Başlık zorunlu/en fazla 300, özet en fazla 4000, kaynak adı zorunlu/en fazla 150 karakterdir. Kaynak bağlantısı en fazla 2000 karakter, ankara.edu.tr veya alt alanında http/https olmalıdır; kullanıcı bilgisi/özel port kabul edilmez. Yayın tarihi zorunlu, 2000–2100 aralığında ve saat dilimi içeren ISO 8601 biçimindedir; UTC saklanır. İstemci `uniqueKey`, `retrievedAt` ve `isManual` göndermez. POST 201 ve öğe, PUT 204 döner. Aynı normalize kaynak bağlantısı zaten varsa 409 `{ "message": "..." }`; geçersiz alanlar 400 ValidationProblemDetails. URL fragment'i ve sondaki slash tekrar anahtarını değiştirmez. Elle oluşturma/düzenleme `isManual=true` yapar.

`DELETE /api/announcements/{id}`: yönetici, başarı 204, olmayan kayıt 404. Kaynakta hâlâ bulunan duyuru bir sonraki içe aktarmada yeniden gelebilir.

### Yemekhane menüsü

Bu sürüm SKS'nin bütün kampüslerde sunulan ortak **öğle** menüsüdür; kampüs/akşam/vejetaryen seçimi yoktur.

`GET /api/meal-menus/today` Türkiye tarihini kullanır:

```json
{
  "date": "2026-11-05",
  "menu": {
    "id": 1,
    "menuDate": "2026-11-05",
    "dishes": ["Örnek çorba", "Örnek ana yemek", "Örnek pilav", "Örnek tatlı"],
    "totalCalories": 1200,
    "sourceName": "Ankara Üniversitesi SKS",
    "sourceUrl": "https://sksbasvuru.ankara.edu.tr/kayit/moduller/yemeklistesi/aylikmenu.php",
    "retrievedAt": "2026-11-05T12:00:00Z",
    "isManual": false
  },
  "message": null
}
```

Menü yoksa **200** ile `{ "date": "2026-11-05", "menu": null, "message": "Bugün için yayımlanmış öğle menüsü bulunmuyor." }` döner. Eski bir günün menüsü bugün için kullanılmaz.

`GET /api/meal-menus?from=2026-11-01&to=2026-11-07` yanıtı `{ "items": [<menü>], "from": "2026-11-01", "to": "2026-11-07" }`. Her iki sınır dahildir, tarih artan sıralanır. Varsayılan başlangıç bugün, bitiş başlangıç +6 gündür. En fazla 63 gün istenebilir; ters/uzun aralık 400. Tarihler yalnız gün bilgisidir; Flutter bunları UTC'ye/yerel saate çevirmemelidir. Menü yoksa `items: []`.

`GET /api/meal-menus/{id}`: tek menü veya 404.

`POST /api/meal-menus` ve `PUT /api/meal-menus/{id}` yönetici isteği:

```json
{
  "menuDate": "2026-11-05",
  "dishes": ["Örnek çorba", "Örnek ana yemek"],
  "totalCalories": null,
  "sourceName": "Ankara Üniversitesi SKS",
  "sourceUrl": "https://sks.ankara.edu.tr/yemek-hizmetleri-2/"
}
```

Tarih zorunlu, 2000–2100 aralığındadır. `dishes` 1–8 adet boş olmayan, en fazla 300 karakterlik yemek adı içerir. `totalCalories` isteğe bağlıdır; verilirse 1–20000 arasıdır, yaklaşık enerji bilgisidir. Kaynak adı/linki duyuru ile aynı kuralları taşır. POST 201 ve öğe, PUT 204; aynı tarihte menü varsa 409. Elle düzenlenen menü `isManual=true` olur ve kaynak yenilemesi tarafından üzerine yazılmaz. `DELETE /api/meal-menus/{id}`: yönetici, 204 veya 404. Resmî kaynaktan silinen bir menü sonraki yenilemede yeniden gelebilir.

### Kaynak yenileme ve durumu

- `POST /api/announcements/refresh`: RSS kaynağını hemen kontrol eder.
- `POST /api/meal-menus/refresh`: resmî aylık menüyü hemen kontrol eder.
- İkisi de yalnız Yönetici rolüne açıktır; istek gövdesi gerekmez. Kaynak adresi kullanıcı isteğinden alınmaz.
- Başarı 200: `{ "success": true, "imported": 10, "changed": 0, "error": null, "skipped": false, "busy": false }`. `imported` kaynaktan okunan kayıt sayısıdır; `changed` yeni duyuru veya eklenen/güncellenen menü sayısıdır. Menü değişmemiş olsa da yeniden yazılıp sayılabilir; bu değer yeni menü sayısı olarak yorumlanmamalıdır.
- Kaynak hatası 503: `{ "message": "Resmî kaynak okunamadı veya biçimi değişti. Mevcut veriler korundu; elle giriş yapabilir veya tekrar yenileyebilirsiniz." }`. Mevcut liste/detay çağrıları çalışmaya devam eder. Aynı kaynak için devam eden başka yenileme varsa 409 ve açıklayıcı mesaj.
- `GET /api/content-sync`: yalnız Yönetici; `id`, `lastAttemptAt`, `lastSuccessAt`, `lastError` alanlı dizi. Henüz denenmemiş kaynak için kayıt olmayabilir. Zamanlar UTC, başarılı yenilemede hata null olur. Sonraki başarısız deneme son başarı zamanını silmez.

MVC portalı yenileme çağrılarını CSRF korumalı POST formlarıyla yapar. Öğrenci mobil ekranları yalnızca okuma uç noktalarını kullanır; kaynak bağlantısını haricî tarayıcıda açabilir ve boş/hata durumlarını ayrı gösterebilir.

## 6. hafta — Akademik takvim (uygulandı)

İki plan belgesinde Berkay'a verilen takvim verisi/API görevi ortak uygulamayla karşılanır. [Kapsam, kaynak ve test rehberi](hafta6-backend.md). Tüm çağrılar JWT ister. Yönetim/yenileme yalnızca Yönetici rolüne açıktır; öğrenci ve kulüp yetkilisi liste/ayrıntı okuyabilir.

### GET /api/academic-calendar/years

Veritabanında mevcut akademik yılları azalan sıralı dizi olarak döndürür: `["2026-2027"]`. Henüz veri yoksa `[]`.

### GET /api/academic-calendar

Örnek: `/api/academic-calendar?academicYear=2026-2027&term=Fall&from=2026-11-01&to=2026-11-30&page=1&pageSize=20`

- `academicYear`: `2026-2027` biçiminde ardışık iki yıl; başlangıç 2000–2099. Verilmezse Türkiye tarihine göre ağustosta değişen akademik yıl kullanılır. Mevcut yıllar `/years` üzerinden seçilebilir; bu varsayım resmî ders başlangıç günü değildir.
- `term`: isteğe bağlı, tam olarak `Fall`, `Spring` veya `YearRound`.
- `scope`: isteğe bağlı, kapsam adıyla tam eşleşir. Resmî genel kaynağın kapsamı `Ön lisans ve lisans (genel takvim)`.
- `from` / `to`: isteğe bağlı `yyyy-MM-dd`. İki uç dahil olmak üzere istenen aralıkla **kesişen** kayıtlar gelir: `endDate >= from`, `startDate <= to`. Böylece devam eden ders dönemi kaybolmaz.
- `page`: varsayılan 1, en az 1. `pageSize`: varsayılan 20, 1–100. Hesaplanan sayfa başlangıcı `int.MaxValue` değerini aşamaz.
- Sıralama başlangıç günü, bitiş günü ve id artandır. Geçersiz yıl/dönem/tarih/sayfalama 400 döner.

```json
{
  "items": [
    {
      "id": 1,
      "academicYear": "2026-2027",
      "scope": "Ön lisans ve lisans (genel takvim)",
      "term": "Fall",
      "title": "Örnek akademik tarih",
      "description": null,
      "startDate": "2026-11-16",
      "endDate": "2026-11-22",
      "sourceName": "Ankara Üniversitesi Öğrenci İşleri",
      "sourceUrl": "https://oidb.ankara.edu.tr/wp-content/uploads/sites/91/2026/06/2026-2027_Yili_Akademik_Takvimi-SON.pdf",
      "sourcePage": 1,
      "uniqueKey": "<64-karakter-SHA256>",
      "retrievedAt": "2026-11-15T12:00:00Z",
      "isManual": false
    }
  ],
  "page": 1,
  "pageSize": 20,
  "totalCount": 1,
  "academicYear": "2026-2027",
  "message": null
}
```

Örnek gövde alan biçimini gösterir. Veri yoksa HTTP 200 ve `{ "items": [], "page": 1, "pageSize": 20, "totalCount": 0, "academicYear": "2026-2027", "message": "Bu filtrelere uygun akademik takvim kaydı bulunmuyor." }` döner.

### GET /api/academic-calendar/{id}

Tek öğeyi yukarıdaki biçimde, kayıt yoksa 404 döndürür. Başlıkta varsa programa özel açıklamalar (`hariç`, açık/uzaktan eğitim vb.) kullanıcıya gösterilmelidir. Genel takvim, PDF'nin diğer fakülte takvimleriyle aynı kabul edilmemelidir.

### POST /api/academic-calendar ve PUT /api/academic-calendar/{id}

Yönetici elle giriş ve düzeltme isteği:

```json
{
  "academicYear": "2026-2027",
  "scope": "Ön lisans ve lisans (genel takvim)",
  "term": "Fall",
  "title": "Örnek akademik tarih",
  "description": "İsteğe bağlı açıklama.",
  "startDate": "2026-11-16",
  "endDate": "2026-11-22",
  "sourceName": "Ankara Üniversitesi Öğrenci İşleri",
  "sourceUrl": "https://oidb.ankara.edu.tr/",
  "sourcePage": 1
}
```

Başlık zorunlu/en fazla 400, kapsam zorunlu/en fazla 200, açıklama en fazla 2000, kaynak adı zorunlu/en fazla 150 karakterdir. Kaynak bağlantısı önceki haftanın resmî alan doğrulamasını kullanır: ankara.edu.tr veya alt alanında http/https, en fazla 2000 karakter, özel port/kullanıcı bilgisi yok. `sourcePage` isteğe bağlı; verilirse 1–50.

Başlangıç ve bitiş zorunlu günlerdir; bitiş başlangıçtan önce olamaz. Her iki gün, belirtilen akademik yılın iki takvim yılı içinde olmalıdır. Tek günlü kayıtlar aynı başlangıç/bitişi kullanır. Geçersiz alanlar 400 ValidationProblemDetails döner. Aynı yıl/kapsam/dönem/başlık/tarih aralığı tekrar kaydedilirse 409 ve `{ "message": "..." }`.

POST 201 ve öğe, PUT 204 döndürür. PUT bulunamayan kayıt için 404. `id`, `uniqueKey`, `retrievedAt`, `isManual` istemci tarafından atanmaz. Ekleme/düzeltme `isManual=true` yapar; düzeltmede kimlik ve mevcut kaynak anahtarı korunur. Manuel düzeltme sonraki otomatik kaynak yenilemesinde korunur.

### DELETE /api/academic-calendar/{id}

Yönetici için 204; bulunamayan kayıt 404. Kaynakta hâlâ bulunan otomatik kayıt sonraki yenilemede yeniden eklenebilir; yeni kimlik alabilir.

### POST /api/academic-calendar/refresh

Yönetici için resmî PDF'yi hemen yeniler; gövde gerekmez. Kaynak adresi yapılandırmadadır. 5. haftanın `ContentSyncResult` biçimini kullanır: başarı 200, bozuk/erişilemeyen kaynak 503 mesaj, aynı kaynak için devam eden yenileme 409 mesaj. İşlem ya tamamen kaydedilir ya geri alınır; hata önceki takvimi ve son başarı zamanını silmez. İçe aktarılan satır sayısı `imported`, yazılan/güncellenen/kaldırılan satır sayısı `changed`; değişmeyen satır da yeniden yazılabilir. Ortak yönetici `GET /api/content-sync` listesinde yeni `id: "academic-calendar"` kaynağı görünür; istemci kaynak sayısını sabit iki varsaymamalıdır.

**Mobil hatırlatıcı entegrasyonu:** `startDate` ve `endDate` saat dilimsiz günlerdir, UTC'ye çevrilmemelidir. Kullanıcının seçtiği gün ve saatle cihaz üzerinde bildirim oluşturulur. `retrievedAt` UTC kayıt zamanıdır. Yerel hatırlatıcıyı `id` ile ilişkilendirirken takvim tarihi değişikliği ve silinen/yeniden oluşturulan kayıtları ele alın; backend yerel bildirimi kendiliğinden güncellemez. Görsel saklama, kişisel hatırlatıcı ve yerel bildirim bu backend API'sinin parçası değildir.

## 7. hafta — Kampüs konumları (uygulandı)

Tüm çağrılar JWT ister. Üç rol de okuyabilir; ekleme, düzenleme ve silme yalnızca Yönetici rolüne açıktır. [Veri kaynağı ve test rehberi](hafta7-backend.md).

### GET /api/campus-locations

Örnek: `/api/campus-locations?search=kimya&type=Academic`

- `search`: isteğe bağlı, en fazla 100 karakter. Ad ve açıklamada arar; büyük/küçük harf ve Türkçe harf farkı gözetmez (`kutuphane` = `KÜTÜPHANE`). Birden fazla kelimenin hepsi geçmelidir.
- `type`: isteğe bağlı, tam olarak `Academic`, `Administrative`, `Library`, `Food`, `Sports`, `Culture` veya `Service`. Başka değer 400 döner.
- `campus`: isteğe bağlı, tam eşleşir (`Tandoğan`).
- Harita bütün işaretleri birlikte gösterdiği için sayfalama yoktur; sıralama ada göredir.

```json
{
  "items": [
    {
      "id": 5,
      "name": "Merkez Kantin",
      "campus": "Tandoğan",
      "type": "Food",
      "description": "Kantin, kafeterya",
      "latitude": 39.935846,
      "longitude": 32.831207,
      "wheelchairAccess": "No",
      "accessibilityInfo": null,
      "sourceUrl": "https://www.openstreetmap.org/node/1198297518"
    }
  ],
  "totalCount": 1,
  "message": null
}
```

Sonuç yoksa HTTP 200, boş `items` ve açıklayıcı `message` döner. `id` değerleri veritabanına göre değişir; koda sabitlenmemelidir. Eski demo konumlarında `latitude`, `longitude` ve bilinen bir `type` bulunmayabilir; istemci bunları haritada göstermemelidir.

`wheelchairAccess`: `Yes`, `Limited`, `No` veya `Unknown`. `Unknown` "erişilemez" değil, "doğrulanmadı" demektir ve kullanıcıya öyle gösterilmelidir.

### GET /api/campus-locations/{id}

Tek öğeyi yukarıdaki biçimde, kayıt yoksa 404 ve `{ "message": "..." }` döndürür.

### POST /api/campus-locations ve PUT /api/campus-locations/{id}

```json
{
  "name": "Örnek Bina",
  "campus": "Tandoğan",
  "type": "Academic",
  "description": "Binadaki bölümler",
  "latitude": 39.9365,
  "longitude": 32.8305,
  "wheelchairAccess": "Limited",
  "accessibilityInfo": "Arka girişte rampa var.",
  "sourceUrl": null
}
```

`name` (en fazla 150), `type`, `latitude` ve `longitude` zorunludur. `campus` verilmezse `Tandoğan`, `wheelchairAccess` verilmezse `Unknown` olur. `description`, `accessibilityInfo` ve `sourceUrl` isteğe bağlı, en fazla 500 karakterdir. Koordinat Ankara çevresinde olmalıdır (enlem 39,5–40,5; boylam 32,0–33,5); enlem ve boylam yer değiştirirse 400 döner. POST 201 ve öğeyi, PUT 204 döndürür. Aynı kampüste aynı ad varsa 409.

### DELETE /api/campus-locations/{id}

204 döner; kayıt yoksa 404. Konumu kullanan etkinlik varsa 409 döner ve konum silinmez.

## 8. hafta — Etkinlik başvuruları (uygulandı)

Tüm çağrılar JWT ister. [Kurallar, belge saklama ve test rehberi](hafta8-backend.md).

Var olan uç noktalardaki değişiklikler:

- `GET /api/events` ve `GET /api/events/{id}` yanıtlarına `occupied` (bekleyen ve onaylanan başvuru sayısı) eklendi.
- Kulüp yetkilisi yalnız kendi kulübünün taslaklarını görür; başka kulübün taslağı 404 döner.
- `PUT /api/events/{id}`: kontenjan `occupied` değerinin altına düşürülürse 409.
- `POST /api/auth/login`: 5 hatalı denemeden sonra hesap 5 dakika kilitlenir ve 429 ile `{ "message": "..." }` döner.

### Öğrenci

| Uç nokta | İşlev | Başarılı |
|---|---|---|
| `GET /api/participations` | Kendi başvuruları, en yeni önce: `items`, `totalCount`, `message` | 200 |
| `GET /api/events/{id}/participation` | Kontenjan ve kendi başvurusu | 200 |
| `POST /api/events/{id}/participation` | Başvurur; gövde `{ "note": "..." }`, not isteğe bağlı, en fazla 500 karakter | 201 |
| `DELETE /api/events/{id}/participation` | Bekleyen veya onaylanan başvuruyu geri çeker, belgesini siler | 204 |
| `PUT /api/events/{id}/participation/document` | Belge ekler veya değiştirir; `multipart/form-data`, alan adı `file` | 204 |
| `GET /api/events/{id}/participation/document` | Kendi belgesini indirir | 200 |
| `DELETE /api/events/{id}/participation/document` | Belgeyi kaldırır | 204 |

`GET /api/events/{id}/participation` örneği:

```json
{
  "capacity": 40,
  "occupied": 1,
  "remaining": 39,
  "canApply": false,
  "message": "Bu etkinliğe zaten başvurdunuz.",
  "application": {
    "id": 7,
    "eventId": 45,
    "eventTitle": "Flutter Atölyesi",
    "clubId": 12,
    "clubName": "Teknoloji Topluluğu",
    "eventDate": "2027-01-11T15:00:00Z",
    "eventStatus": "Published",
    "status": "Pending",
    "note": "Katılmak istiyorum.",
    "documentName": "belge.pdf",
    "appliedAt": "2026-12-28T19:56:00Z",
    "decidedAt": null
  }
}
```

Başvuru yoksa `application` null olur. `GET /api/participations` ve `POST` aynı `application` biçimini kullanır. `status`: `Pending`, `Approved`, `Rejected` veya `Cancelled`.

### Yönetici ve ilgili kulübün yetkilisi

| Uç nokta | İşlev | Başarılı |
|---|---|---|
| `GET /api/events/{id}/participants?status=&page=1&pageSize=20` | Başvurular: `items` (`id`, `fullName`, `email`, `status`, `note`, `documentName`, `appliedAt`, `decidedAt`), `totalCount`, `capacity`, `occupied` | 200 |
| `PUT /api/events/{id}/participants/{participantId}` | Karar; gövde `{ "status": "Approved" }` veya `"Rejected"` | 204 |
| `GET /api/events/{id}/participants/{participantId}/document` | Başvuru belgesini indirir | 200 |

### Hatalar

- 400: Geçersiz not, karar, filtre, sayfa veya belge (yalnız PDF, JPG, PNG; en fazla 5 MB).
- 403: Rol uygun değil veya etkinlik başka kulübün.
- 404: Etkinlik (öğrenci için taslak dahil), başvuru veya belge yok.
- 409: Kontenjan dolu, zaten başvurulmuş, başvuru reddedilmiş, etkinlik iptal edilmiş ya da tarihi geçmiş, belge karardan sonra değiştirilmek istenmiş. Neden `message` alanındadır.

### Kulüp takibi

`GET /api/clubs` ve `GET /api/clubs/{id}` yanıtlarına `followerCount` ve `isFollowing` (giriş yapan kullanıcı için) eklendi.

- `PUT /api/clubs/{id}/follow`: takip eder. 204; kulüp yoksa 404.
- `DELETE /api/clubs/{id}/follow`: takibi bırakır. 204.

İkisi de yalnız Öğrenci rolüne açıktır ve tekrarlanabilir; yinelenen istek takip tarihini değiştirmez.

### Bildirimler

`GET /api/notifications` her role açıktır; son 30 günün en yeni 50 bildirimini döner:

```json
{
  "items": [
    {
      "type": "NewEvent",
      "title": "Flutter Atölyesi",
      "source": "Teknoloji Topluluğu",
      "date": "2026-12-28T20:15:00Z",
      "eventId": 45,
      "announcementId": null,
      "isNew": true
    }
  ],
  "unreadCount": 1
}
```

`type`: `NewEvent` (takip edilen kulüp), `ApplicationApproved`, `ApplicationRejected`, `EventCancelled` (bekleyen veya onaylanan başvuru varsa) ya da `Announcement`. İstemci tanımadığı türü atlamalıdır.

`PUT /api/notifications/seen`, gövde `{ "until": "<gösterilen en yeni bildirimin date değeri>" }`: o ana kadarki bildirimleri okunmuş sayar, 204 döner. Daha eski bir değer gönderilirse kayıt değişmez.
