using System.Linq.Expressions;
using System.Security.Claims;
using AnkuApp.Api.Contracts;
using AnkuApp.Api.Data;
using AnkuApp.Api.Models;
using AnkuApp.Api.Participation;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace AnkuApp.Api.Controllers;

/// <summary>
/// Etkinlik başvuruları. Öğrenci yalnız kendi başvurusunu, kulüp yetkilisi yalnız kendi
/// kulübünün etkinliklerine gelenleri, yönetici hepsini görür ve yönetir.
/// Değişiklikler etkinlik satırını kilitler; eşzamanlı istekler kontenjanı aşamaz.
/// </summary>
[ApiController, Route("api"), Authorize]
public class ParticipationController(AppDbContext db, ParticipationDocumentStore documents, TimeProvider clock) : ControllerBase
{
    private const string Student = "Öğrenci";
    private const string Admin = "Yönetici";
    private const string Managers = "Yönetici,Kulüp Yetkilisi";
    // Dosya sınırının üstünde multipart başlıkları için pay
    private const int MaxUploadRequestBytes = ParticipationRules.MaxDocumentBytes + 64 * 1024;

    private static readonly Expression<Func<EventParticipant, ParticipationResponse>> ToResponse = p => new(
        p.Id, p.EventId, p.Event.Title, p.Event.ClubId, p.Event.Club.Name, p.Event.EventDate, p.Event.Status.ToString(),
        p.Status.ToString(), p.Note, p.DocumentName, p.AppliedAt, p.DecidedAt);

    private string UserId => User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "";
    private DateTime UtcNow => clock.GetUtcNow().UtcDateTime;

    // ---- Öğrenci ----

    [HttpGet("participations"), Authorize(Roles = Student)]
    public async Task<IActionResult> Mine(CancellationToken ct)
    {
        var items = await db.EventParticipants.AsNoTracking()
            .Where(p => p.UserId == UserId)
            .OrderByDescending(p => p.AppliedAt).ThenByDescending(p => p.Id)
            .Select(ToResponse).ToListAsync(ct);
        return Ok(new { items, totalCount = items.Count, message = items.Count == 0 ? "Henüz bir etkinliğe başvurmadınız." : null });
    }

    /// <summary>Etkinlik ayrıntısındaki başvuru düğmesi için kontenjan ve öğrencinin kendi başvurusu.</summary>
    [HttpGet("events/{eventId:int}/participation"), Authorize(Roles = Student)]
    public async Task<IActionResult> Get(int eventId, CancellationToken ct)
    {
        var item = await db.Events.AsNoTracking().SingleOrDefaultAsync(e => e.Id == eventId && e.Status != EventStatus.Draft, ct);
        if (item is null) return MissingEvent();
        var occupied = await OccupiedAsync(eventId, ct);
        var application = await FindMineAsync(eventId, ct);
        var current = application is null ? (ParticipationStatus?)null : Enum.Parse<ParticipationStatus>(application.Status);
        var blocked = ParticipationRules.ReapplyBlockedReason(current)
            ?? ParticipationRules.ClosedReason(item, UtcNow)
            ?? (occupied >= item.Capacity ? FullMessage : null);
        return Ok(new
        {
            item.Capacity,
            occupied,
            remaining = Math.Max(0, item.Capacity - occupied),
            canApply = blocked is null,
            message = blocked,
            application
        });
    }

    [HttpPost("events/{eventId:int}/participation"), Authorize(Roles = Student)]
    [ProducesResponseType<ParticipationResponse>(StatusCodes.Status201Created)]
    public async Task<IActionResult> Apply(int eventId, ParticipationRequest request, CancellationToken ct)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(ct);
        var item = await db.LockEventAsync(eventId, ct);
        if (item is null || item.Status == EventStatus.Draft) return MissingEvent();
        if (ParticipationRules.ClosedReason(item, UtcNow) is { } closed) return Refused(closed);

        var application = await MineAsync(eventId, ct);
        if (ParticipationRules.ReapplyBlockedReason(application?.Status) is { } blocked) return Refused(blocked);
        if (await OccupiedAsync(eventId, ct) >= item.Capacity) return Refused(FullMessage);

        if (application is null)
        {
            application = new EventParticipant { EventId = eventId, UserId = UserId };
            db.EventParticipants.Add(application);
        }
        application.Status = ParticipationStatus.Pending;
        application.Note = string.IsNullOrWhiteSpace(request.Note) ? null : request.Note.Trim();
        application.AppliedAt = UtcNow;
        application.DecidedAt = null;
        await db.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        return CreatedAtAction(nameof(Get), new { eventId }, await FindMineAsync(eventId, ct));
    }

    [HttpDelete("events/{eventId:int}/participation"), Authorize(Roles = Student)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> Cancel(int eventId, CancellationToken ct)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(ct);
        var item = await db.LockEventAsync(eventId, ct);
        var application = item is null ? null : await MineAsync(eventId, ct);
        if (application is null || application.Status == ParticipationStatus.Cancelled) return MissingApplication();
        if (item!.EventDate <= UtcNow) return Refused("Tarihi geçen etkinliğin başvurusu geri çekilemez.");
        // Ret kararı silinip yeniden başvurulamasın
        if (application.Status == ParticipationStatus.Rejected) return Refused("Reddedilen başvuru geri çekilemez.");

        var document = application.DocumentPath;
        application.Status = ParticipationStatus.Cancelled;
        application.DecidedAt = null;
        application.DocumentPath = application.DocumentName = null;
        await db.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        documents.Delete(document);
        return NoContent();
    }

    /// <summary>Belgeyi ekler veya değiştirir; yalnız başvuru beklerken yapılabilir.</summary>
    [HttpPut("events/{eventId:int}/participation/document"), Authorize(Roles = Student)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [RequestSizeLimit(MaxUploadRequestBytes), RequestFormLimits(MultipartBodyLengthLimit = MaxUploadRequestBytes)]
    public async Task<IActionResult> UploadDocument(int eventId, IFormFile file, CancellationToken ct)
    {
        if (file.Length is 0 or > ParticipationRules.MaxDocumentBytes)
            return BadRequest(new { message = "Belge boş olamaz ve en fazla 5 MB olabilir." });
        using var buffer = new MemoryStream((int)file.Length);
        await file.CopyToAsync(buffer, ct);
        var content = buffer.ToArray();
        if (ParticipationRules.DocumentExtension(file.FileName, content) is not { } extension)
            return BadRequest(new { message = "Belge PDF, JPG veya PNG olmalıdır." });

        return await ChangeDocumentAsync(eventId, ParticipationRules.CleanDocumentName(file.FileName),
            () => documents.SaveAsync(content, extension, ct), ct);
    }

    [HttpDelete("events/{eventId:int}/participation/document"), Authorize(Roles = Student)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public Task<IActionResult> DeleteDocument(int eventId, CancellationToken ct) =>
        ChangeDocumentAsync(eventId, null, null, ct);

    [HttpGet("events/{eventId:int}/participation/document"), Authorize(Roles = Student)]
    public async Task<IActionResult> MyDocument(int eventId, CancellationToken ct) =>
        DocumentFile(await db.EventParticipants.AsNoTracking().SingleOrDefaultAsync(p => p.EventId == eventId && p.UserId == UserId, ct));

    // ---- Yönetici ve kulüp yetkilisi ----

    [HttpGet("events/{eventId:int}/participants"), Authorize(Roles = Managers)]
    public async Task<IActionResult> List(int eventId, string? status = null, int page = 1, int pageSize = 20, CancellationToken ct = default)
    {
        var offset = ((long)page - 1) * pageSize;
        if (page < 1 || pageSize is < 1 or > 100 || offset > int.MaxValue)
            return BadRequest(new { message = "Sayfalama bilgileri geçersiz." });
        ParticipationStatus? filter = null;
        if (!string.IsNullOrWhiteSpace(status))
        {
            if (!Enum.TryParse<ParticipationStatus>(status, true, out var parsed) || !Enum.IsDefined(parsed))
                return BadRequest(new { message = "Geçersiz başvuru durumu." });
            filter = parsed;
        }

        var item = await db.Events.AsNoTracking().Include(e => e.Club).SingleOrDefaultAsync(e => e.Id == eventId, ct);
        if (item is null) return MissingEvent();
        if (!CanManage(item)) return Forbid();

        var query = db.EventParticipants.AsNoTracking().Where(p => p.EventId == eventId);
        if (filter is not null) query = query.Where(p => p.Status == filter);
        var totalCount = await query.CountAsync(ct);
        var items = await query.OrderBy(p => p.AppliedAt).ThenBy(p => p.Id).Skip((int)offset).Take(pageSize)
            .Select(p => new ParticipantResponse(p.Id, p.User.FullName, p.User.Email, p.Status.ToString(),
                p.Note, p.DocumentName, p.AppliedAt, p.DecidedAt))
            .ToListAsync(ct);
        return Ok(new { items, page, pageSize, totalCount, item.Capacity, occupied = await OccupiedAsync(eventId, ct) });
    }

    [HttpPut("events/{eventId:int}/participants/{id:int}"), Authorize(Roles = Managers)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> Decide(int eventId, int id, ParticipationDecisionRequest request, CancellationToken ct)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(ct);
        var item = await db.LockEventAsync(eventId, ct);
        if (item is null) return MissingEvent();
        await db.Entry(item).Reference(e => e.Club).LoadAsync(ct);
        if (!CanManage(item)) return Forbid();

        var application = await db.EventParticipants.SingleOrDefaultAsync(p => p.Id == id && p.EventId == eventId, ct);
        if (application is null) return MissingApplication();
        if (application.Status == request.Decision) return NoContent();
        if (application.Status == ParticipationStatus.Cancelled) return Refused("Öğrenci bu başvuruyu geri çekti.");
        if (ParticipationRules.ClosedReason(item, UtcNow) is { } closed) return Refused(closed);
        // Reddedilen başvurunun yeri boşalmıştı; sonradan onaylanırken yeniden yer gerekir
        if (application.Status == ParticipationStatus.Rejected && await OccupiedAsync(eventId, ct) >= item.Capacity)
            return Refused(FullMessage);

        application.Status = request.Decision;
        application.DecidedAt = UtcNow;
        await db.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
        return NoContent();
    }

    [HttpGet("events/{eventId:int}/participants/{id:int}/document"), Authorize(Roles = Managers)]
    public async Task<IActionResult> ParticipantDocument(int eventId, int id, CancellationToken ct)
    {
        var item = await db.Events.AsNoTracking().Include(e => e.Club).SingleOrDefaultAsync(e => e.Id == eventId, ct);
        if (item is null) return MissingEvent();
        if (!CanManage(item)) return Forbid();
        return DocumentFile(await db.EventParticipants.AsNoTracking().SingleOrDefaultAsync(p => p.Id == id && p.EventId == eventId, ct));
    }

    // ---- Ortak ----

    private const string FullMessage = "Etkinliğin kontenjanı dolu.";

    private bool CanManage(Event item) =>
        User.IsInRole(Admin) || (UserId.Length > 0 && item.Club.AuthorizedUserId == UserId);

    private Task<int> OccupiedAsync(int eventId, CancellationToken ct) =>
        db.EventParticipants.Where(p => p.EventId == eventId).CountAsync(ParticipationRules.HoldsSeat, ct);

    private Task<EventParticipant?> MineAsync(int eventId, CancellationToken ct) =>
        db.EventParticipants.SingleOrDefaultAsync(p => p.EventId == eventId && p.UserId == UserId, ct);

    private Task<ParticipationResponse?> FindMineAsync(int eventId, CancellationToken ct) =>
        db.EventParticipants.AsNoTracking().Where(p => p.EventId == eventId && p.UserId == UserId)
            .Select(ToResponse).SingleOrDefaultAsync(ct);

    private async Task<IActionResult> ChangeDocumentAsync(int eventId, string? name, Func<Task<string>>? save, CancellationToken ct)
    {
        string? saved = null, previous;
        try
        {
            await using var transaction = await db.Database.BeginTransactionAsync(ct);
            var item = await db.LockEventAsync(eventId, ct);
            var application = item is null ? null : await MineAsync(eventId, ct);
            if (application is null || application.Status == ParticipationStatus.Cancelled) return MissingApplication();
            if (application.Status != ParticipationStatus.Pending)
                return Refused("Belge yalnız başvuru beklerken değiştirilebilir.");
            if (ParticipationRules.ClosedReason(item!, UtcNow) is { } closed) return Refused(closed);

            previous = application.DocumentPath;
            if (save is not null) saved = await save();
            application.DocumentPath = saved;
            application.DocumentName = name;
            await db.SaveChangesAsync(ct);
            await transaction.CommitAsync(ct);
        }
        catch
        {
            documents.Delete(saved); // Kayda bağlanamayan dosya diskte kalmasın
            throw;
        }
        documents.Delete(previous);
        return NoContent();
    }

    private IActionResult DocumentFile(EventParticipant? application)
    {
        if (application?.DocumentPath is not { } path || documents.OpenRead(path) is not { } stream)
            return NotFound(new { message = "Belge bulunamadı." });
        Response.Headers.XContentTypeOptions = "nosniff";
        Response.Headers.CacheControl = "no-store";
        return File(stream, ParticipationRules.DocumentContentType(path), application.DocumentName);
    }

    private NotFoundObjectResult MissingEvent() => NotFound(new { message = "Etkinlik bulunamadı." });
    private NotFoundObjectResult MissingApplication() => NotFound(new { message = "Başvuru bulunamadı." });
    private ConflictObjectResult Refused(string message) => Conflict(new { message });
}

/// <summary>Öğrencinin kendi başvurusu.</summary>
public record ParticipationResponse(
    int Id,
    int EventId,
    string EventTitle,
    int ClubId,
    string ClubName,
    DateTime EventDate,
    string EventStatus,
    string Status,
    string? Note,
    string? DocumentName,
    DateTime AppliedAt,
    DateTime? DecidedAt);

/// <summary>Yönetici ve kulüp yetkilisinin gördüğü başvuru.</summary>
public record ParticipantResponse(
    int Id,
    string FullName,
    string? Email,
    string Status,
    string? Note,
    string? DocumentName,
    DateTime AppliedAt,
    DateTime? DecidedAt);
