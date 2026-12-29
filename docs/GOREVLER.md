# AnküApp — Görev Panosu

İki dersin plan belgesi ([BLM4587 Flutter](plan/BLM4587-flutter-plan.md), [BLM4581 Web](plan/BLM4581-web-plan.md)) **aynı ürünü** anlatıyor: tek PostgreSQL veritabanı, tek ASP.NET Core Web API, bunun üzerinde bir MVC yönetim portalı ve bir Flutter mobil uygulaması. Bu pano iki belgenin haftalık işlerini birleştirip kişi bazında görevlere böler.

- **B** = Berkay Bozlar (`BerkayBozlar`), **Y** = Yiğithan Başağa (`yigithan-basaga`)
- Bir görev bitince `[ ]` → `[x]` yapıp aynı commit'e ekleyin.
- Her hafta: ikiniz de **kendi hesabınızdan** commit/push; o haftanın lideri ilgili ders için **en az 5 dk video**yu Drive'a yükler.

## Takvim ve video sorumluları

Belgelerde kesin olan tarihler: başlangıç **21 Ekim**, ilk video ve iskelet **25 Ekim**, ilk gösterim **18 Kasım**, teslim **23 Aralık**. Ara tarihler bunlardan çıkarılmıştır (hafta Pazartesi–Pazar, video Pazar'a kadar); vize haftası 9–15 Kasım varsayılmıştır, gerçek tarihle düzeltin.

| Hafta | Tarih (tahmini) | Flutter dersi lideri / videosu | Web dersi lideri / videosu |
|---|---|---|---|
| 1 | 21–25 Eki | B | B |
| 2 | 26 Eki–1 Kas | B | Y |
| 3 | 2–8 Kas | B | B |
| — | 9–15 Kas | Vize, video yok | Vize, video yok |
| 4 | 16–22 Kas (**18 Kas gösterim**) | B | Y |
| 5 | 23–29 Kas | Y | B |
| 6 | 30 Kas–6 Ara | Y | Y |
| 7 | 7–13 Ara | Y | B |
| 8 | 14–20 Ara | Y | Y |
| 9 | 21–27 Ara (**23 Ara teslim**) | Y | Y |

> **Not:** İki belgenin liderlik dağılımı farklı (Flutter: B 1–4, Y 5–9; Web: B 1-3-5-7, Y 2-4-6-8-9). Bu yüzden 2, 4, 5 ve 7. haftalarda iki dersin videosunu farklı kişiler çeker. Kasıtlı değilse belgeleri teslimden önce eşitleyin.

## Mimari kararlar (iki belgeden çıkanlar)

- Klasörler: `backend/AnkuApp.Api` (Web API), `backend/AnkuApp.Web` (MVC portal), `mobile/` (Flutter).
- Flutter veritabanına **hiç** bağlanmaz; her şey Web API üzerinden. Mobilde kimlik doğrulama **JWT**, MVC'de Identity cookie.
- Roller: **Yönetici**, **Kulüp Yetkilisi**, **Öğrenci**. Kulüp Yetkilisi yalnız kendi kulübünün içeriğini yönetir.
- Events CRUD **iki yerde** olmalı: MVC portalında yönetim formları (Web dersi) ve Flutter'da yöneticiye özel GET/POST/PUT/DELETE ekranları (Flutter dersi).
- Harici hazır API yok: harita OpenStreetMap + MapLibre; duyuru/menü/takvim resmî RSS/HTML'den günlük görevle çekilir, tekrar önleme anahtarı + yönetici elle giriş/yenileme yedeği.
- Sıra: önce uygulama içi akışlar ve yerel hatırlatıcılar; FCM push ve ayrıntılı rota temel işlevler kararlı olunca.
- Flutter paketleri: dio, go_router, flutter_secure_storage, flutter_riverpod, maplibre_gl, geolocator, image_picker, flutter_local_notifications, timezone, intl; FCM sonra.

## Hafta 1 — İskelet (21–25 Eki)

- [x] **B** ASP.NET Core MVC + Web API projeleri, `AnkuApp.slnx`, `/api/health` ([PR #1](https://github.com/BerkayBozlar/Anku-App/pull/1))
- [x] **B** İlk veri modeli taslağı — [veritabani-taslagi.md](veritabani-taslagi.md) ([PR #2](https://github.com/BerkayBozlar/Anku-App/pull/2))
- [x] **B** API sözleşmesi: Flutter'ın çağıracağı ilk uç noktalar (auth, events) — istek/yanıt örnekleriyle [api-sozlesmesi.md](api-sozlesmesi.md)
- [x] **B** İlk video (her iki ders için, B lider)
- [x] **Y** `mobile/` altında Flutter projesi (`tr.edu.ankara.anku_app`), Android emülatörde çalışan ilk ekranlar: ana sayfa, 7 modül kartı, alt gezinme
- [x] **Y** Web API bağlantı ayarı: `API_BASE_URL` (emülatörde `http://10.0.2.2:5080`), dio ile `/api/health` sonucu ana sayfadaki kartta
- [x] **Y** Harita denemesi: maplibre_gl + OSM ile Tandoğan merkezli harita ekranı
- [x] **B+Y** Görev panosu (bu belge)
- [x] **B+Y** Kabul ölçütleri: yedi modülün her biri için "bitti" tanımı (aşağıdaki modül listesine birer satır)
- [x] **Y** Kendi hesabından ilk commit/push

## Hafta 2 — Kimlik doğrulama ve veri katmanı

- [X] **B** Npgsql + EF Core, `AppDbContext`, Users/Clubs/Events/EventParticipants/Announcements/CampusLocations varlıkları, ilk migration
- [X] **B** ASP.NET Core Identity (`ApplicationUser`), 3 rolün seed'i, örnek yönetici/kulüp yetkilisi/öğrenci hesapları
- [X] **B** API'de JWT üretimi: `POST /api/auth/login` (+ gerekiyorsa `register`), rol claim'leri
- [x] **Y** MVC'de giriş/çıkış (API'nin `/api/auth/login` uç noktası + cookie oturumu), Yönetici ve Kulüp Yetkilisi için rol bazlı menü, responsive ana düzen (`_Layout`)
- [x] **Y** Flutter giriş ve öğrenci kayıt ekranı, token'ı flutter_secure_storage'da saklama, dio interceptor ile `Authorization` başlığı (401'de oturum kapanır)
- [x] **Y** go_router ile rol bazlı gezinme (Yönetim sekmesi yalnız Yönetici), riverpod ile oturum durumu, profil ve çıkış
- [X] **B+Y** Karşılıklı kod inceleme (her PR'ı diğeri onaylasın)

> İki belge bu haftayı farklı bölüyor (Flutter belgesi Identity'yi B'ye, Web belgesi "giriş, roller"i Y'ye veriyor). Yukarıdaki bölüşüm bir öneri: Identity/JWT altyapısı B, MVC ve Flutter giriş arayüzleri Y. Kendi aranızda netleştirin.

## Hafta 3 — Events CRUD

- [x] **B** `EventsController`: GET (liste + detay), POST, PUT, DELETE; DTO + validation; Club-Events 1:N
- [x] **B** Swagger UI (şu an yalnız `AddOpenApi` var), JWT ile Swagger'dan test; yetki: Yönetici her şey, Kulüp Yetkilisi kendi kulübü
- [x] **B** Örnek veri (kulüpler, etkinlikler, Tandoğan konumları) ve temel API testleri
- [x] **Y** MVC portalında kulüp ve etkinlik yönetim formları (liste, ekle, düzenle, sil, doğrulama mesajları); portalın ihtiyacı olan `/api/clubs` uç noktaları
- [x] **Y** Flutter API istemcisi (events repository) ve yöneticiye özel etkinlik liste/ekle/düzenle/sil ekranları; hata ve boş durumlar

## Vize haftası (9–15 Kas, tahmini) — plan dışı, video yok

## Hafta 4 — 18 Kasım ilk gösterim

- [x] **B** Backend kararlılığı ve demo verisi: Development'a özel `--seed-demo`, 2 kulüp/2 konum/6 etkinlik, sayfalama taşması düzeltmesi ve 45 API/MVC entegrasyon kontrolü ([rehber](demo-hafta4.md))
- [x] **Y** Flutter'da öğrenci için kulüp-etkinlik akışı (liste → detay): Keşfet, arama, kulüp filtresi, yaklaşan/geçmiş ve yayın durumu
- [x] **Y** Tandoğan haritasının temel sürümü: OSM, yakınlaştırma/kaydırma ve kampüse dönüş
- [x] **Y** Flutter/MVC entegrasyonu: ortak API, yayın görünürlüğü ve [otomatik entegrasyon kontrolü](../scripts/Test-Week4Integration.ps1)
- [ ] **B+Y** Demo provası: giriş + roller, responsive MVC portalı, Events CRUD (portal + Flutter + Swagger), etkinlik akışı, harita

Teknik kontroller tamamlandı; birlikte prova ve video için [4. hafta demo rehberi](demo-hafta4.md). Haritadaki işaretler, arama, GPS ve yönlendirme 7. haftada; takip/katılım 8. haftada yapılacak.

## Hafta 5 — Duyurular ve yemekhane menüsü

- [x] **B** Resmî duyuru kaynağı için günde bir çalışan zamanlanmış görev (HttpClient + BackgroundService), kaynak bağlantısı, `UniqueKey` ile tekrar önleme
- [x] **B** Kaynak bozulursa: yöneticinin elle duyuru girişi ve "şimdi yenile" uç noktası/portal butonu
- [x] **B** Yemekhane menüsü verisi ve API'si: SKS aylık listesinden ortak öğle menüsü, tarih/kaynak bilgisi ve yönetici elle giriş yedeği
- [x] **Y** Flutter duyuru akışı ve yemekhane menüsü ekranları: duyuru listesi (arama, sayfalama, boş/hata durumu), ayrıntı ve kaynağı tarayıcıda açma; 7 günlük öğle menüsü, hafta geçişi, menüsüz gün, kaynak ve son güncelleme bilgisi

Backend ve MVC yönetimi `main`de: 23 birim testi, 5. hafta entegrasyon kontrolleri ve önceki haftanın 45 kontrolü geçti. [5. hafta kurulum, test ve mobil entegrasyon rehberi](hafta5-backend.md).

## Hafta 6 — Ders programı görseli, akademik takvim, hatırlatıcılar

- [x] **B** Akademik takvim verisi ve API desteği: resmî PDF'den genel güz/bahar takvimi, yıl/dönem/tarih filtreleri, yönetici elle giriş/yenileme, migration ve testler ([6. hafta rehberi](hafta6-backend.md))
- [x] **Y** Ders/sınav programı görseli: image_picker ile galeriden seçme, cihazda saklama, yakınlaştırma, değiştirme, silme
- [x] **Y** Akademik takvim ekranı; kişisel hatırlatıcılar ve flutter_local_notifications + timezone ile yerel bildirim

Berkay'ın iki plan belgesindeki aynı görev, `feature/week6-academic-calendar` branch'inde ortak backend ile tamamlandı. 57 birim testi ve 45 takvim entegrasyon kontrolü geçti; önceki haftaların 39 ve 45 kontrolü de başarılı. [PR #16](https://github.com/BerkayBozlar/Anku-App/pull/16) ile `main`e girdi.

## Hafta 7 — Harita ve not hesaplayıcı

- [x] **B** CampusLocations verisi (bina/tesis, koordinat, erişilebilirlik) ve API; portal etkinlik formunda konum seçimi; test ([7. hafta rehberi](hafta7-backend.md))
- [x] **Y** MapLibre + OSM ile Tandoğan işaretleri, arama, geolocator ile GPS konumu, temel yönlendirme ([mobil notlar](hafta7-mobil.md))
- [x] **Y** Not hesaplayıcı: sınırsız kalem, ağırlık, hedef final, ulaşılamayan hedef uyarısı, baraj kontrolü

## Hafta 8 — Kulüp takibi, katılım, güvenlik, bildirim

- [x] **B** Katılım API'si: başvuru, kontenjan, başvuru durumu, belge yükleme; portalda başvuru onaylama sayfası ([8. hafta rehberi](hafta8-backend.md))
- [x] **B** Güvenlik kontrolü: rol/sahiplik kontrolleri, gizli bilgilerin (bağlantı dizesi, JWT anahtarı) depoda olmaması
- [x] **Y** Flutter kulüp takip akışı, etkinliğe başvuru ve durum ekranları ([mobil notlar](hafta8-mobil.md))
- [x] **Y** Uygulama içi bildirim: takip edilen kulüpler, başvuru sonuçları ve yeni duyurular (isteğe bağlı FCM eklenmedi)
- [ ] **B+Y** Entegrasyon testi

## Hafta 9 — 23 Aralık teslim

- [ ] **B+Y** Yedi modülün uçtan uca testi, farklı telefon/tablet boyutları, responsive portal kontrolü
- [x] **B** Backend, migration, Swagger son hali; README'de kurulum ve migration adımları ([9. hafta teslim rehberi](hafta9-teslim.md))
- [ ] **Y** Mobil paket (APK), son entegrasyon, sunum
- [ ] **B+Y** Örnek veri, final video/demo, son push

## Yedi modül kontrol listesi (teslimde hepsi temel sürümüyle çalışmalı)

- [ ] **Tandoğan kampüs haritası:** Harita açılır; bina ve tesis işaretleri görüntülenir; kullanıcı arama yapabilir, GPS konumunu görebilir ve seçilen noktaya temel yönlendirme alabilir.
- [ ] **Ders ve sınav programı görseli:** Kullanıcı galeriden görsel seçebilir; görsel cihazda saklanır, yakınlaştırılabilir, değiştirilebilir ve silinebilir.
- [ ] **Duyurular ve bildirimler:** Resmî kaynaktan alınan duyurular tekrar oluşturmadan listelenir; ayrıntı ve kaynak bağlantısı açılır; yeni içerik uygulama içinde bildirilir.
- [ ] **Kulüpler ve etkinlikler:** Öğrenci kulüp ve etkinlikleri listeleyip ayrıntılarını görebilir, kulüp takip edebilir ve uygun etkinliğe başvurabilir; yetkili roller kapsamları içinde etkinlik CRUD işlemlerini yapabilir.
- [ ] **Yemekhane menüsü:** Güncel yemek menüsü tarih ve kaynak bilgisiyle API üzerinden alınır; veri olmadığında anlaşılır bir boş veya hata durumu gösterilir.
- [ ] **Akademik takvim ve hatırlatıcılar:** Akademik tarihler listelenir; kullanıcı seçtiği tarih için cihazında çalışan yerel hatırlatıcı oluşturabilir ve silebilir.
- [ ] **Not hesaplama:** Kullanıcı sınırsız değerlendirme kalemi ve ağırlık girebilir; ağırlıklı notu ve hedef final notunu hesaplayabilir; ulaşılamayan hedef ve baraj durumu için uyarı görür.
