# 8. hafta — Kulüp takibi, başvuru ekranları ve bildirimler

Katılım API'si ve güvenlik için [8. hafta backend rehberine](hafta8-backend.md) bakın. Bu bölüm iki migration'ın da uygulanmış olmasını ister; `AddClubFollowersAndNotifications` takip tablosunu ve bildirim zamanlarını ekler.

## Kulüp takibi

- Öğrenci kulüp ayrıntısındaki **Takip et** düğmesiyle kulübü takip eder, aynı yerden bırakır. Takipçi sayısını herkes görür.
- Keşfet → Kulüpler sekmesindeki **Takip ettiklerim** yalnız takip edilen kulüpleri gösterir.

## Etkinlik başvurusu

- Etkinlik ayrıntısındaki **Başvuru** bölümü boş yeri, başvuru durumunu veya başvurunun neden kapalı olduğunu gösterir. Yalnız öğrenciye görünür.
- Başvururken isteğe bağlı not yazılır (en fazla 500 karakter). Başvuru beklerken PDF, JPG veya PNG belge (en fazla 5 MB) eklenir, değiştirilir ve kaldırılır. Dosya `file_picker` ile seçilir; depolama izni gerekmez.
- Bekleyen veya onaylanan başvuru, etkinlik tarihi geçene kadar geri çekilebilir.
- Keşfet'in sağ üstündeki **Başvurularım** bütün başvuruları durumlarıyla listeler.

## Uygulama içi bildirimler

Ana sayfadaki zil okunmamış sayısını gösterir. Ekranda son 30 günün en fazla 50 bildirimi vardır:

- takip edilen kulübün, takipten sonra yayımladığı etkinlik
- başvurunun onaylanması veya reddedilmesi
- başvurulan etkinliğin iptali
- yeni duyuru

Uygulama açıkken dakikada bir ve öne getirilince yenilenir. Ekran açılınca bildirimler okunmuş sayılır; bu bilgi hesapta tutulur. Migration'dan önce yayımlanan etkinliklerin yayın zamanı bilinmediği için bunlar bildirilmez.

**Sınır:** Uygulama kapalıyken telefona bildirim gelmez. Bunun için FCM ve bir Firebase projesi gerekir; bu sürüme eklenmedi.

## Doğrulama

`mobile` klasöründe `flutter analyze` ve `flutter test`; API için `scripts/Test-Week8Integration.ps1`.

28 Aralık 2026 sonuçları: 174 mobil test ve takip/bildirim dahil 49 API kontrolü başarılı. Android emülatöründe takip, notlu başvuru, PDF yükleme, karardan sonra yüklemenin reddi, geri çekip yeniden başvurma, zil sayacı, bildirimden etkinliğe geçiş ve Başvurularım denendi. Gerçek telefonda deneme yapılmadı.
