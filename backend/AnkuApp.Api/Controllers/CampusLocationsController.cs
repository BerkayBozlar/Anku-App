using System.Linq.Expressions;
using AnkuApp.Api.Content;
using AnkuApp.Api.Contracts;
using AnkuApp.Api.Data;
using AnkuApp.Api.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace AnkuApp.Api.Controllers;

[ApiController, Route("api/campus-locations"), Authorize]
public class CampusLocationsController(AppDbContext db) : ControllerBase
{
    private static readonly Expression<Func<CampusLocation, CampusLocationResponse>> ToResponse = c => new(
        c.Id, c.Name, c.Campus, c.Type, c.Description, c.Latitude, c.Longitude,
        c.WheelchairAccess, c.AccessibilityInfo, c.SourceUrl);

    // Harita bütün işaretleri birlikte gösterdiği için sayfalama yok.
    [HttpGet]
    public async Task<IActionResult> List(string? search = null, string? type = null, string? campus = null, CancellationToken ct = default)
    {
        if (type is not null && !CampusLocationRules.Types.Contains(type))
            return BadRequest(new { message = $"Tür şunlardan biri olmalıdır: {string.Join(", ", CampusLocationRules.Types)}." });
        if (search?.Length > 100)
            return BadRequest(new { message = "Arama metni en fazla 100 karakter olabilir." });

        var query = db.CampusLocations.AsNoTracking();
        if (type is not null) query = query.Where(c => c.Type == type);
        if (!string.IsNullOrWhiteSpace(campus)) query = query.Where(c => c.Campus == campus.Trim());
        var items = await query.OrderBy(c => c.Name).ThenBy(c => c.Id).Select(ToResponse).ToListAsync(ct);
        // Türkçe harf eşlemesi veritabanının yerel ayarına bırakılmaz; konum sayısı az olduğu için bellekte aranır.
        if (!string.IsNullOrWhiteSpace(search))
            items = items.Where(c => CampusLocationRules.Matches(search, c.Name, c.Description)).ToList();
        return Ok(new { items, totalCount = items.Count, message = items.Count == 0 ? "Bu aramaya uygun kampüs konumu bulunmuyor." : null });
    }

    [HttpGet("{id:int}")]
    public async Task<IActionResult> Get(int id, CancellationToken ct) =>
        await FindAsync(id, ct) is { } item ? Ok(item) : Missing();

    [HttpPost, Authorize(Roles = "Yönetici")]
    [ProducesResponseType<CampusLocationResponse>(StatusCodes.Status201Created)]
    public async Task<IActionResult> Create(CampusLocationRequest request, CancellationToken ct)
    {
        var item = new CampusLocation();
        Apply(item, request);
        db.CampusLocations.Add(item);
        if (!await SaveAsync(ct)) return Duplicate();
        return CreatedAtAction(nameof(Get), new { id = item.Id }, await FindAsync(item.Id, ct));
    }

    [HttpPut("{id:int}"), Authorize(Roles = "Yönetici")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> Update(int id, CampusLocationRequest request, CancellationToken ct)
    {
        var item = await db.CampusLocations.FindAsync([id], ct);
        if (item is null) return Missing();
        Apply(item, request);
        return await SaveAsync(ct) ? NoContent() : Duplicate();
    }

    [HttpDelete("{id:int}"), Authorize(Roles = "Yönetici")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> Delete(int id, CancellationToken ct)
    {
        var item = await db.CampusLocations.FindAsync([id], ct);
        if (item is null) return Missing();
        // Yabancı anahtar SetNull olduğundan silme, etkinliklerin konumunu sessizce boşaltırdı.
        if (await db.Events.AnyAsync(e => e.CampusLocationId == id, ct))
            return Conflict(new { message = "Bu konumu kullanan etkinlikler olduğu için silinemiyor." });
        db.CampusLocations.Remove(item);
        await db.SaveChangesAsync(ct);
        return NoContent();
    }

    private Task<CampusLocationResponse?> FindAsync(int id, CancellationToken ct) =>
        db.CampusLocations.AsNoTracking().Where(c => c.Id == id).Select(ToResponse).SingleOrDefaultAsync(ct);

    private static void Apply(CampusLocation item, CampusLocationRequest request)
    {
        item.Name = request.Name.Trim();
        item.Campus = request.Campus.Trim();
        item.Type = request.Type;
        item.Description = NullIfEmpty(request.Description);
        item.Latitude = request.Latitude;
        item.Longitude = request.Longitude;
        item.WheelchairAccess = request.WheelchairAccess;
        item.AccessibilityInfo = NullIfEmpty(request.AccessibilityInfo);
        item.SourceUrl = NullIfEmpty(request.SourceUrl);
    }

    private static string? NullIfEmpty(string? value) => string.IsNullOrWhiteSpace(value) ? null : value.Trim();
    private NotFoundObjectResult Missing() => NotFound(new { message = "Kampüs konumu bulunamadı." });
    private ConflictObjectResult Duplicate() => Conflict(new { message = "Bu kampüste aynı adla bir konum zaten var." });
    private async Task<bool> SaveAsync(CancellationToken ct)
    {
        try { await db.SaveChangesAsync(ct); return true; }
        catch (DbUpdateException ex) when (ex.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation }) { return false; }
    }
}

public record CampusLocationResponse(
    int Id,
    string Name,
    string Campus,
    string? Type,
    string? Description,
    double? Latitude,
    double? Longitude,
    string WheelchairAccess,
    string? AccessibilityInfo,
    string? SourceUrl);
