
# AnküApp - Veritabanı Taslağı

## Veritabanı Teknolojisi
- PostgreSQL
- Entity Framework Core
- ASP.NET Core Identity
- Code First / Migrations

## 1. ApplicationUsers
Kullanıcı hesapları ve kimlik doğrulama.

Örnek alanlar:
- Id (PK)
- FullName
- Email

Kullanıcı rolleri ASP.NET Core Identity ile yönetilecektir.

## 2. Clubs
Üniversite öğrenci kulüpleri.

- Id (PK)
- Name
- Description
- SocialMediaUrl
- AuthorizedUserId (FK)

İlişki:
Bir kullanıcı birden fazla kulübün yetkilisi olabilir.

## 3. Events
Kulüplerin oluşturduğu etkinlikler.

- Id (PK)
- ClubId (FK)
- CampusLocationId (FK, opsiyonel)
- Title
- Description
- EventDate
- Capacity
- Status

İlişki:
Bir kulübün birden fazla etkinliği olabilir.

## 4. EventParticipants
Etkinlik başvuruları ve katılımcılar.

- Id (PK)
- EventId (FK)
- UserId (FK)
- Status (Pending, Approved, Rejected, Cancelled)
- Note (opsiyonel)
- AppliedAt
- DecidedAt (opsiyonel)
- DocumentPath (opsiyonel)
- DocumentName (opsiyonel)

İlişki:
Bir etkinliğe birden fazla başvuru yapılabilir.

8. haftada uygulandı: `EventId` + `UserId` benzersizdir, bir öğrencinin aynı etkinliğe tek kaydı olur. Başvurusu olan etkinliğin silinmesi veritabanında da engellenir (Restrict).

### ClubFollowers (8. hafta)
Öğrencilerin takip ettiği kulüpler.

- ClubId (PK, FK)
- UserId (PK, FK)
- FollowedAt

Bildirimler için ayrıca `Events.StatusChangedAt` (son yayımlanma veya iptal anı) ve kullanıcıda `NotificationsSeenAt` tutulur. Ayrı bir bildirim tablosu yoktur.

## 5. Announcements
Üniversite duyuruları.

- Id (PK)
- Title
- SourceUrl
- PublishedAt
- UniqueKey

5. haftada uygulandı: ayrıca `Summary`, `SourceName`, `RetrievedAt` ve `IsManual` alanları bulunur. Normalize edilmiş kaynak bağlantısının SHA-256 karşılığı `UniqueKey` üzerinde benzersiz indeks vardır; `PublishedAt` indekslidir. Tarih alanları UTC tutulur.

## 6. CampusLocations
Kampüsteki binalar ve önemli noktalar.

- Id (PK)
- Campus
- Name
- Type
- Description
- Latitude
- Longitude
- WheelchairAccess (Yes, Limited, No, Unknown)
- AccessibilityInfo
- SourceUrl

7. haftada `Description`, `WheelchairAccess`, `SourceUrl` ve uzunluk sınırları eklendi; `Campus` + `Name` üzerinde benzersiz indeks vardır. Tandoğan konumları aynı migration ile gelir.

İlişki:
Bir konum birden fazla etkinlikle ilişkilendirilebilir.

## Notlar
Bu belge ilk hafta hazırlanan taslak veri modelidir.
Tabloların alanları geliştirme sırasında
ihtiyaca göre genişletilebilir.

ASP.NET Core Identity kendi kullanıcı ve rol
tablolarını oluşturabilir.

Identity, Clubs, ClubFollowers, Events, CampusLocations ve EventParticipants uygulandı.

## 7. MealMenus (5. haftada uygulandı)

SKS'nin kampüslerde ortak sunulan öğle menüsü. `Id`, `MenuDate` (date), `Dishes` (PostgreSQL text[]), `TotalCalories` (isteğe bağlı), `SourceName`, `SourceUrl`, `RetrievedAt` (UTC), `IsManual`. `MenuDate` üzerinde benzersiz indeks vardır. Elle düzeltilen menüler otomatik içe aktarmada değiştirilmez.

## 8. ContentSyncStates (5. haftada uygulandı)

`Id` (`announcements` veya `meal-menus`), `LastAttemptAt`, `LastSuccessAt`, `LastError`. Son deneme kalıcıdır; Türkiye tarihine göre aynı gün yeniden başlatılan API günlük kontrolü tekrarlamaz. Kaynak hatasında son başarı zamanı ve mevcut içerikler korunur.

## 9. AcademicCalendarEntries (6. haftada uygulandı)

`Id`, `AcademicYear`, `Scope`, `Term`, `Title`, `Description`, `StartDate`, `EndDate`, `SourceName`, `SourceUrl`, `SourcePage`, `UniqueKey`, `RetrievedAt`, `IsManual`. Başlangıç/bitiş PostgreSQL `date`, son kayıt zamanı UTC'dir. Bitiş başlangıçtan önce olamaz (veritabanı check kısıtı). `UniqueKey` ve yıl/kapsam/dönem/başlık/tarih aralığı üzerinde benzersiz indeksler; yıl/başlangıç üzerinde listeleme indeksi vardır.

`ContentSyncStates` ayrıca `academic-calendar` kaynağını tutar. Kişisel hatırlatıcılar bu tabloda saklanmaz; 6. hafta planında cihaz tarafında Yiğithan'ın görevidir.
