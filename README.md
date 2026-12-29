# Ankü-App
Ankara University Campus Management Web Portal and Flutter Mobile Application

## Proje Belgeleri
- [Görev panosu (haftalık görevler, kim ne yapıyor)](docs/GOREVLER.md)
- [BLM4587 Flutter plan belgesi](docs/plan/BLM4587-flutter-plan.md)
- [BLM4581 Web plan belgesi](docs/plan/BLM4581-web-plan.md)
- [Veritabanı taslağı](docs/veritabani-taslagi.md)
- [4. hafta ilk gösterim ve entegrasyon rehberi](docs/demo-hafta4.md)
- [5. hafta duyuru/menü API'si, kurulum ve test rehberi](docs/hafta5-backend.md)
- [6. hafta akademik takvim API'si ve mobil entegrasyon rehberi](docs/hafta6-backend.md)
- [7. hafta kampüs konumları API'si ve test rehberi](docs/hafta7-backend.md)
- [8. hafta etkinlik başvuruları ve güvenlik rehberi](docs/hafta8-backend.md)
- [8. hafta kulüp takibi, mobil başvuru ve bildirimler](docs/hafta8-mobil.md)
- [9. hafta teslim ve test rehberi](docs/hafta9-teslim.md)

## Haftalık Proje Videoları
[Haftalık Proje Videoları – Google Drive](https://drive.google.com/drive/folders/1nl9wWlVjwhCP9dYb0tzGQ9k32NIIHGIA?usp=sharing)

Her hafta yapılan geliştirmeler, görev dağılımı ve çalışan uygulamanın gösterimi bu bağlantıdan ulaşabilirsiniz.

## Yerel çalıştırma

1. .NET 10 SDK'yı (ASP.NET Core çalışma zamanı en az **10.0.16**) ve PostgreSQL'i kurun. PostgreSQL'i başlatın ve geliştirici kullanıcısının yazabildiği bir veritabanı oluşturun. Kurulu çalışma zamanını `dotnet --list-runtimes` ile kontrol edin.
2. İlk kurulumda aşağıdaki yer tutucuları kendi yerel değerlerinizle değiştirip depo kökünden çalıştırın. Mevcut kurulumda aynı ayarları kullanabilirsiniz. Gizli değerleri depoya eklemeyin.

   ```powershell
   $jwtKey = [Convert]::ToBase64String([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
   dotnet user-secrets set "ConnectionStrings:DefaultConnection" "Host=localhost;Port=5432;Database=ankuapp;Username=<yerel-kullanıcı>;Password=<yerel-parola>" --project backend/AnkuApp.Api
   dotnet user-secrets set "Jwt:Key" $jwtKey --project backend/AnkuApp.Api
   dotnet user-secrets set "Jwt:Issuer" "AnkuApp.Api" --project backend/AnkuApp.Api
   dotnet user-secrets set "Jwt:Audience" "AnkuApp.Clients" --project backend/AnkuApp.Api
   dotnet user-secrets set "Seed:AdminPassword" "<yerel-yönetici-parolası>" --project backend/AnkuApp.Api
   dotnet user-secrets set "Seed:ClubPassword" "<yerel-kulüp-parolası>" --project backend/AnkuApp.Api
   dotnet user-secrets set "Seed:StudentPassword" "<yerel-öğrenci-parolası>" --project backend/AnkuApp.Api
   ```

   Demo parolalarında en az 8 karakter, büyük ve küçük harf, rakam ve özel karakter kullanın. Demo hesapları ve örnek kayıtlar için [teslim rehberine](docs/hafta9-teslim.md) bakın.
3. İlk kurulumda ve güncel kodu çektikten sonra, API kapalıyken migration'ları uygulayın. Komut hem boş veritabanını hem daha önceki şemayı günceller. Mevcut veriyi saklamak için yükseltme öncesi veritabanını ve `backend/AnkuApp.Api/App_Data/participation-documents` klasörünü yedekleyin.

   ```powershell
   dotnet tool restore
   dotnet ef database update --project backend/AnkuApp.Api -- --environment Development
   dotnet ef migrations has-pending-model-changes --project backend/AnkuApp.Api -- --environment Development
   ```

4. Demo kayıtları isteniyorsa `dotnet run --project backend/AnkuApp.Api --launch-profile http -- --seed-demo` komutunu çalıştırın. Development'a özel komut eksik kayıtları ekler ve çıkar.
5. API ve portalı ayrı terminallerde başlatın.

   ```powershell
   dotnet run --project backend/AnkuApp.Api --launch-profile http
   dotnet run --project backend/AnkuApp.Web --launch-profile http
   ```

   [API sağlık kontrolü](http://localhost:5080/api/health), [Swagger](http://localhost:5080/swagger/index.html), [yönetim portalı](http://localhost:5025). Android emülatörü API'ye `http://10.0.2.2:5080` üzerinden ulaşır. Flutter kurulumu için [mobil README](mobile/README.md).
