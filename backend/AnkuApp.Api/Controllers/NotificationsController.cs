using System.Security.Claims;
using AnkuApp.Api.Contracts;
using AnkuApp.Api.Data;
using AnkuApp.Api.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace AnkuApp.Api.Controllers;

/// <summary>
/// Uygulama içi bildirimler. Ayrı bir bildirim tablosu yoktur; liste takip edilen kulüplerin
/// etkinliklerinden, kullanıcının başvurularından ve yeni duyurulardan her istekte oluşturulur.
/// </summary>
[ApiController, Route("api/notifications"), Authorize]
public class NotificationsController(AppDbContext db, TimeProvider clock) : ControllerBase
{
    private const int MaxItems = 50;
    private const int Days = 30;

    private string UserId => User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "";

    [HttpGet]
    public async Task<IActionResult> List(CancellationToken ct)
    {
        var userId = UserId;
        var since = clock.GetUtcNow().UtcDateTime.AddDays(-Days);
        var seenAt = await db.Users.Where(u => u.Id == userId).Select(u => u.NotificationsSeenAt).SingleOrDefaultAsync(ct);

        var events = await db.ClubFollowers.AsNoTracking()
            .Where(f => f.UserId == userId)
            .SelectMany(f => f.Club.Events
                .Where(e => e.Status == EventStatus.Published && e.StatusChangedAt >= f.FollowedAt && e.StatusChangedAt >= since))
            .OrderByDescending(e => e.StatusChangedAt).Take(MaxItems)
            .Select(e => new NotificationResponse("NewEvent", e.Title, e.Club.Name, e.StatusChangedAt!.Value, e.Id, null))
            .ToListAsync(ct);

        var mine = db.EventParticipants.AsNoTracking().Where(p => p.UserId == userId);
        var decisions = await mine
            .Where(p => p.DecidedAt >= since && (p.Status == ParticipationStatus.Approved || p.Status == ParticipationStatus.Rejected))
            .OrderByDescending(p => p.DecidedAt).Take(MaxItems)
            .Select(p => new NotificationResponse(
                p.Status == ParticipationStatus.Approved ? "ApplicationApproved" : "ApplicationRejected",
                p.Event.Title, p.Event.Club.Name, p.DecidedAt!.Value, p.EventId, null))
            .ToListAsync(ct);
        var cancellations = await mine
            .Where(p => p.Event.Status == EventStatus.Cancelled && p.Event.StatusChangedAt >= since
                && (p.Status == ParticipationStatus.Pending || p.Status == ParticipationStatus.Approved))
            .OrderByDescending(p => p.Event.StatusChangedAt).Take(MaxItems)
            .Select(p => new NotificationResponse("EventCancelled", p.Event.Title, p.Event.Club.Name, p.Event.StatusChangedAt!.Value, p.EventId, null))
            .ToListAsync(ct);

        // Kaynak ilk kez okunduğunda gelen eski duyurular yeni sayılmaz
        var announcements = await db.Announcements.AsNoTracking()
            .Where(a => a.RetrievedAt >= since && a.PublishedAt >= since)
            .OrderByDescending(a => a.RetrievedAt).ThenByDescending(a => a.PublishedAt).Take(MaxItems)
            .Select(a => new NotificationResponse("Announcement", a.Title, a.SourceName, a.RetrievedAt, null, a.Id))
            .ToListAsync(ct);

        var items = events.Concat(decisions).Concat(cancellations).Concat(announcements)
            .OrderByDescending(n => n.Date).Take(MaxItems)
            .Select(n => n with { IsNew = seenAt is null || n.Date > seenAt })
            .ToList();
        return Ok(new { items, unreadCount = items.Count(n => n.IsNew) });
    }

    [HttpPut("seen")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> Seen(NotificationsSeenRequest request, CancellationToken ct)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        var until = request.Until!.Value.UtcDateTime;
        if (until > now) until = now;
        var userId = UserId;
        // Eski bir istek daha yeni okunma zamanını geri almasın
        await db.Users.Where(u => u.Id == userId && (u.NotificationsSeenAt == null || u.NotificationsSeenAt < until))
            .ExecuteUpdateAsync(s => s.SetProperty(u => u.NotificationsSeenAt, until), ct);
        return NoContent();
    }
}

/// <param name="Type">NewEvent, ApplicationApproved, ApplicationRejected, EventCancelled veya Announcement.</param>
/// <param name="Source">Kulüp veya duyuru kaynağının adı.</param>
public record NotificationResponse(
    string Type,
    string Title,
    string Source,
    DateTime Date,
    int? EventId,
    int? AnnouncementId)
{
    public bool IsNew { get; init; }
}
