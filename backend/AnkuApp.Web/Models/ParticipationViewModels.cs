using AnkuApp.Web.Services;

namespace AnkuApp.Web.Models;

/// <summary>API'deki başvuru durumları ve portalda gösterilen adları.</summary>
public static class ParticipationStatuses
{
    public const string Pending = "Pending";
    public const string Approved = "Approved";
    public const string Rejected = "Rejected";
    public const string Cancelled = "Cancelled";

    public static readonly string[] All = [Pending, Approved, Rejected, Cancelled];

    public static string DisplayName(string? status) => status switch
    {
        Pending => "Bekliyor",
        Approved => "Onaylandı",
        Rejected => "Reddedildi",
        Cancelled => "Geri çekildi",
        _ => status ?? "-"
    };

    public static string BadgeClass(string? status) => status switch
    {
        Pending => "text-bg-warning",
        Approved => "text-bg-success",
        Rejected => "text-bg-danger",
        _ => "text-bg-secondary"
    };
}

public class ParticipantListViewModel
{
    public required EventDto Event { get; init; }

    public ParticipantPage? Page { get; init; }

    public string? Status { get; init; }

    /// <summary>Tarihi geçen ya da yayında olmayan etkinlikte karar değiştirilemez.</summary>
    public bool CanDecide { get; init; }

    public string? LoadError { get; init; }
}
