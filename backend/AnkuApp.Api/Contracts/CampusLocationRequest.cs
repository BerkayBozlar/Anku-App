using System.ComponentModel.DataAnnotations;
using AnkuApp.Api.Content;

namespace AnkuApp.Api.Contracts;

public sealed class CampusLocationRequest : IValidatableObject
{
    [Required, MaxLength(150)] public string Name { get; set; } = "";
    [Required, MaxLength(50)] public string Campus { get; set; } = "Tandoğan";
    [Required] public string Type { get; set; } = "";
    [MaxLength(500)] public string? Description { get; set; }
    [Required] public double? Latitude { get; set; }
    [Required] public double? Longitude { get; set; }
    [Required] public string WheelchairAccess { get; set; } = "Unknown";
    [MaxLength(500)] public string? AccessibilityInfo { get; set; }
    [MaxLength(500)] public string? SourceUrl { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (!CampusLocationRules.Types.Contains(Type))
            yield return new($"Tür şunlardan biri olmalıdır: {string.Join(", ", CampusLocationRules.Types)}.", [nameof(Type)]);
        if (!CampusLocationRules.WheelchairValues.Contains(WheelchairAccess))
            yield return new("Tekerlekli sandalye erişimi Yes, Limited, No veya Unknown olmalıdır.", [nameof(WheelchairAccess)]);
        if (Latitude is { } latitude && Longitude is { } longitude && !CampusLocationRules.IsInAnkara(latitude, longitude))
            yield return new("Koordinatlar Ankara sınırları dışında; enlem ve boylamı kontrol edin.", [nameof(Latitude), nameof(Longitude)]);
        if (!string.IsNullOrWhiteSpace(SourceUrl) &&
            !(Uri.TryCreate(SourceUrl.Trim(), UriKind.Absolute, out var uri) && (uri.Scheme == Uri.UriSchemeHttp || uri.Scheme == Uri.UriSchemeHttps)))
            yield return new("Kaynak geçerli bir http veya https bağlantısı olmalıdır.", [nameof(SourceUrl)]);
    }
}
