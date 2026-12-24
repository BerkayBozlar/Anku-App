using System.Globalization;
using System.Text;

namespace AnkuApp.Api.Content;

public static class CampusLocationRules
{
    public static readonly string[] Types = ["Academic", "Administrative", "Library", "Food", "Sports", "Culture", "Service"];
    public static readonly string[] WheelchairValues = ["Yes", "Limited", "No", "Unknown"];

    // Ankara çevresi: enlem ve boylamın yer değiştirmesi gibi giriş hatalarını yakalar.
    public static bool IsInAnkara(double latitude, double longitude) =>
        latitude is >= 39.5 and <= 40.5 && longitude is >= 32.0 and <= 33.5;

    /// <summary>"KÜTÜPHANE", "kütüphane" ve "kutuphane" aynı metne dönüşür; I/İ/ı/i ayrımı kaldırılır.</summary>
    public static string Fold(string text)
    {
        var result = new StringBuilder(text.Length);
        foreach (var c in text.Normalize(NormalizationForm.FormD))
        {
            if (CharUnicodeInfo.GetUnicodeCategory(c) == UnicodeCategory.NonSpacingMark) continue;
            result.Append(c == 'ı' ? 'i' : char.ToLowerInvariant(c));
        }
        return result.ToString();
    }

    /// <summary>Aranan her kelime metinlerin birinde geçmelidir.</summary>
    public static bool Matches(string search, params string?[] texts)
    {
        var target = Fold(string.Join(' ', texts));
        return Fold(search).Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries).All(word => target.Contains(word, StringComparison.Ordinal));
    }
}
