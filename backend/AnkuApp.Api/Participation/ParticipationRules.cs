using System.Linq.Expressions;
using AnkuApp.Api.Models;

namespace AnkuApp.Api.Participation;

public static class ParticipationRules
{
    public const int MaxDocumentBytes = 5 * 1024 * 1024;
    public const int MaxDocumentNameLength = 150;

    /// <summary>Kontenjanda yer tutan başvurular. Bekleyenler de sayılır; böylece onay kontenjanı aşamaz.</summary>
    public static readonly Expression<Func<EventParticipant, bool>> HoldsSeat =
        p => p.Status == ParticipationStatus.Pending || p.Status == ParticipationStatus.Approved;

    /// <summary>Etkinlik başvuru, belge ve karar değişikliğine kapalıysa nedeni; açıksa null.</summary>
    public static string? ClosedReason(Event item, DateTime utcNow) =>
        item.Status == EventStatus.Cancelled ? "Bu etkinlik iptal edildi."
        : item.Status != EventStatus.Published ? "Bu etkinlik henüz yayında değil."
        : item.EventDate <= utcNow ? "Bu etkinliğin tarihi geçti."
        : null;

    /// <summary>Öğrencinin mevcut kaydı yeni başvuruya engelse nedeni.</summary>
    public static string? ReapplyBlockedReason(ParticipationStatus? current) => current switch
    {
        null or ParticipationStatus.Cancelled => null,
        ParticipationStatus.Rejected => "Bu etkinliğe başvurunuz reddedildi.",
        _ => "Bu etkinliğe zaten başvurdunuz."
    };

    /// <summary>Dosyanın türünü uzantısına ve ilk baytlarına göre belirler; kabul edilmiyorsa null.</summary>
    public static string? DocumentExtension(string fileName, ReadOnlySpan<byte> header)
    {
        var extension = Path.GetExtension(fileName).ToLowerInvariant();
        return extension switch
        {
            ".pdf" when header.StartsWith("%PDF-"u8) => ".pdf",
            ".png" when header.StartsWith((ReadOnlySpan<byte>)[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) => ".png",
            ".jpg" or ".jpeg" when header.StartsWith((ReadOnlySpan<byte>)[0xFF, 0xD8, 0xFF]) => ".jpg",
            _ => null
        };
    }

    public static string DocumentContentType(string path) => Path.GetExtension(path) switch
    {
        ".pdf" => "application/pdf",
        ".png" => "image/png",
        ".jpg" => "image/jpeg",
        _ => "application/octet-stream"
    };

    /// <summary>Klasör yolunu ve denetim karakterlerini atar, uzantıyı koruyarak kısaltır.</summary>
    public static string CleanDocumentName(string fileName)
    {
        var name = fileName[(fileName.LastIndexOfAny(['/', '\\']) + 1)..];
        name = new string(name.Where(c => !char.IsControl(c)).ToArray()).Trim();
        if (name.Length <= MaxDocumentNameLength) return name;
        var extension = Path.GetExtension(name);
        return name[..(MaxDocumentNameLength - extension.Length)] + extension;
    }
}
