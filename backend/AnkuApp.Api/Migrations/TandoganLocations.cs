namespace AnkuApp.Api.Migrations;

/// <summary>
/// AddCampusLocationDetails migration'ının eklediği Tandoğan konumları. Koordinat ve erişim bilgisi
/// OpenStreetMap'ten (© OpenStreetMap katkıcıları, ODbL), derslik bilgisi üniversitenin sayfalarından alındı.
/// Uygulanmış migration değişmesin diye bu liste düzenlenmez; düzeltmeler yönetici API'siyle yapılır.
/// </summary>
public static class TandoganLocations
{
    public sealed record Row(string Name, string Type, string? Description, double Latitude, double Longitude, string WheelchairAccess, string OsmElement)
    {
        public string SourceUrl => $"https://www.openstreetmap.org/{OsmElement}";
    }

    public static readonly Row[] All =
    [
        new("Fen Fakültesi A Blok", "Academic", "Kimya ve Biyoloji: Büyük Kimya Anfisi, Küçük Kimya Anfisi, Süreyya Aybar Anfisi, Mithat Ali Tolunay Anfisi, Botanik Dershanesi ve laboratuvarlar", 39.9354246, 32.8321841, "Unknown", "way/418645282"),
        new("Fen Fakültesi B Blok", "Academic", "Fizik, Matematik ve İstatistik: Büyük Fizik Anfisi, Küçük Fizik Anfisi, Saffet Süray Anfisi, Matematik ve İstatistik dershaneleri", 39.9345948, 32.8311078, "Unknown", "way/418645256"),
        new("Fen Fakültesi C Blok", "Academic", "Biyoloji: Hikmet Birand Dershanesi, Sistematik I ve II dershaneleri", 39.9365009, 32.8313423, "Unknown", "way/419040734"),
        new("Fen Fakültesi D Blok", "Academic", "Kırmızı Salon; Biyoloji, Kimya Mühendisliği, Mekanik ve Mikroelektronik laboratuvarları", 39.9356986, 32.8294415, "Unknown", "relation/6231132"),
        new("Fen Fakültesi E Blok", "Academic", "Astronomi ve Uzay Bilimleri Bölümü (2. kat); Otto Gerngross, Emir Gülbaran, Kreiken ve Astronomi dershaneleri", 39.9354072, 32.8301692, "Unknown", "way/419244174"),
        new("F Blok", "Academic", "Fizik Mühendisliği derslikleri (F1, F14, YLD1)", 39.9364851, 32.8303858, "Unknown", "way/419040765"),
        new("Eczacılık Fakültesi", "Academic", null, 39.9357104, 32.8344088, "Unknown", "way/419040729"),
        new("Diş Hekimliği Fakültesi", "Academic", null, 39.9379285, 32.8253823, "Unknown", "way/1116355088"),
        new("Ankara Nükleer Araştırma ve Eğitim Merkezi", "Academic", null, 39.9366815, 32.8283626, "Unknown", "way/419244186"),
        new("Ord. Prof. Dr. Şevket Aziz Kansu Binası", "Administrative", "Kütüphane ve Dokümantasyon Daire Başkanlığı (B girişi, 5. kat)", 39.9387603, 32.8260710, "Unknown", "way/419230093"),
        new("Bilgi İşlem", "Administrative", null, 39.9385012, 32.8264820, "Unknown", "way/419230095"),
        new("Tandoğan Öğrenme Merkezi", "Library", "Fen Fakültesi kütüphanesi, çalışma alanları", 39.9353966, 32.8297649, "Unknown", "way/419244149"),
        new("Yemekhane", "Food", "Öğrenci yemekhanesi, D Blok", 39.9356644, 32.8297027, "Unknown", "node/6362871521"),
        new("Merkez Kantin", "Food", "Kantin, kafeterya", 39.9358460, 32.8312070, "No", "node/1198297518"),
        new("Olimpik Yüzme Havuzu", "Sports", "Havuz, yüzme", 39.9377945, 32.8271854, "Unknown", "node/12395793901"),
        new("Tenis Kortları", "Sports", null, 39.9359895, 32.8289978, "Unknown", "way/419244143"),
        new("Futbol Sahası", "Sports", null, 39.9357459, 32.8306931, "Unknown", "way/677373352"),
        new("Basketbol Sahası", "Sports", null, 39.9354973, 32.8309611, "Unknown", "way/679517559"),
        new("Voleybol Sahası", "Sports", null, 39.9355241, 32.8306581, "Unknown", "way/679517558"),
        new("Oyuncak Müzesi", "Culture", "Müze", 39.9386161, 32.8280156, "Unknown", "node/14366285306"),
        new("Açık Hava Amfisi", "Culture", "Amfi tiyatro", 39.9371977, 32.8286579, "Unknown", "way/677098829"),
        new("Bankamatikler", "Service", "ATM, banka", 39.9354310, 32.8331829, "Unknown", "node/6486126494"),
    ];
}
