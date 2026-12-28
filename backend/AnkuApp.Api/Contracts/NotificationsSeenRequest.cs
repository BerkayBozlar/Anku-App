using System.ComponentModel.DataAnnotations;

namespace AnkuApp.Api.Contracts;

public sealed class NotificationsSeenRequest
{
    /// <summary>Ekranda gösterilen en yeni bildirimin zamanı; sonradan gelenler okunmamış kalır.</summary>
    [Required(ErrorMessage = "Zaman zorunludur.")]
    public DateTimeOffset? Until { get; set; }
}
