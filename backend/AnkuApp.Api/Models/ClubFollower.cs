namespace AnkuApp.Api.Models;

public class ClubFollower
{
    public int ClubId { get; set; }
    public Club Club { get; set; } = null!;

    public string UserId { get; set; } = string.Empty;
    public ApplicationUser User { get; set; } = null!;

    /// <summary>Kulübün yalnız bu andan sonra yayımlanan etkinlikleri bildirilir.</summary>
    public DateTime FollowedAt { get; set; }
}
