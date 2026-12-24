namespace AnkuApp.Api.Models;

public class CampusLocation
{
    public int Id { get; set; }

    public string Name { get; set; } = string.Empty;

    public string Campus { get; set; } = "Tandoğan";

    /// <summary>Haritadaki işaret türü; değerler <c>CampusLocationRules.Types</c> içindedir.</summary>
    public string? Type { get; set; }

    /// <summary>Binadaki bölüm ve birimler; aramada ada ek olarak kullanılır.</summary>
    public string? Description { get; set; }

    public double? Latitude { get; set; }
    public double? Longitude { get; set; }

    /// <summary>Tekerlekli sandalye erişimi: Yes, Limited, No veya doğrulanmadıysa Unknown.</summary>
    public string WheelchairAccess { get; set; } = "Unknown";

    public string? AccessibilityInfo { get; set; }

    /// <summary>Koordinatın alındığı OpenStreetMap öğesi veya başka bir kaynak.</summary>
    public string? SourceUrl { get; set; }

    public ICollection<Event> Events { get; set; }
        = new List<Event>();
}
