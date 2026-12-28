namespace AnkuApp.Api.Models;

public enum ParticipationStatus
{
    Pending,
    Approved,
    Rejected,
    /// <summary>Öğrenci başvurusunu geri çekti; yeniden başvurursa aynı kayıt kullanılır.</summary>
    Cancelled
}

public class EventParticipant
{
    public int Id { get; set; }

    public int EventId { get; set; }
    public Event Event { get; set; } = null!;

    public string UserId { get; set; } = string.Empty;
    public ApplicationUser User { get; set; } = null!;

    public ParticipationStatus Status { get; set; } = ParticipationStatus.Pending;
    public string? Note { get; set; }

    public DateTime AppliedAt { get; set; }
    public DateTime? DecidedAt { get; set; }

    /// <summary>Belgenin belge klasöründeki rastgele adı; dışarıya verilmez.</summary>
    public string? DocumentPath { get; set; }
    /// <summary>Öğrencinin yüklediği dosyanın adı.</summary>
    public string? DocumentName { get; set; }
}
