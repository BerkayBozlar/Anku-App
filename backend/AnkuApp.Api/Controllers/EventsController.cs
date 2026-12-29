
using AnkuApp.Api.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using AnkuApp.Api.Contracts;
using AnkuApp.Api.Models;
using AnkuApp.Api.Participation;
using System.Security.Claims;

namespace AnkuApp.Api.Controllers;

[ApiController]
[Route("api/events")]
[Authorize]
public class EventsController : ControllerBase
{
    private readonly AppDbContext _context;

    private readonly ParticipationDocumentStore _documents;

    public EventsController(
        AppDbContext context,
        ParticipationDocumentStore documents)
    {
        _context = context;
        _documents = documents;
    }

    // GET /api/events
    [HttpGet]
    public async Task<IActionResult> GetAll(
        [FromQuery] int page = 1,
        [FromQuery] int pageSize = 20,
        [FromQuery] string? search = null,
        [FromQuery] int? clubId = null,
        [FromQuery] DateTimeOffset? from = null,
        [FromQuery] DateTimeOffset? to = null,
        [FromQuery] string? order = null,
        [FromQuery] string? status = null)
    {
        var offset = ((long)page - 1) * pageSize;
        if (page < 1 || pageSize < 1 || pageSize > 100 || offset > int.MaxValue)
        {
            return BadRequest(new
            {
                message = "Sayfalama bilgileri geçersiz."
            });
        }

        var sortOrder = order?.Trim();
        if (!string.IsNullOrEmpty(sortOrder) &&
            !string.Equals(sortOrder, "asc", StringComparison.OrdinalIgnoreCase) &&
            !string.Equals(sortOrder, "desc", StringComparison.OrdinalIgnoreCase))
        {
            return BadRequest(new
            {
                message = "Sıralama asc veya desc olmalıdır."
            });
        }

        var query = ReadableEvents();

        if (!string.IsNullOrWhiteSpace(status))
        {
            if (!Enum.TryParse<EventStatus>(status, true, out var eventStatus) ||
                !Enum.IsDefined(eventStatus))
            {
                return BadRequest(new { message = "Geçersiz etkinlik durumu." });
            }

            query = query.Where(e => e.Status == eventStatus);
        }

        if (!string.IsNullOrWhiteSpace(search))
        {
            var term = search.Trim();

            query = query.Where(e =>
                EF.Functions.ILike(e.Title, $"%{term}%"));
        }

        if (clubId.HasValue)
        {
            query = query.Where(e =>
                e.ClubId == clubId.Value);
        }

        if (from.HasValue)
        {
            var fromUtc = from.Value.UtcDateTime;

            query = query.Where(e =>
                e.EventDate >= fromUtc);
        }

        if (to.HasValue)
        {
            var toUtc = to.Value.UtcDateTime;
            query = query.Where(e => e.EventDate < toUtc);
        }

        var totalCount = await query.CountAsync();

        var orderedQuery = string.Equals(
            sortOrder, "desc", StringComparison.OrdinalIgnoreCase)
            ? query.OrderByDescending(e => e.EventDate).ThenByDescending(e => e.Id)
            : query.OrderBy(e => e.EventDate).ThenBy(e => e.Id);

        var items = await orderedQuery
            .Skip((int)offset)
            .Take(pageSize)
            .Select(e => new
            {
                e.Id,
                e.ClubId,
                ClubName = e.Club.Name,
                e.CampusLocationId,
                e.Title,
                e.Description,
                e.EventDate,
                e.Capacity,
                Occupied = e.Participants.AsQueryable()
                    .Count(ParticipationRules.HoldsSeat),
                Status = e.Status.ToString()
            })
            .ToListAsync();

        return Ok(new
        {
            items,
            page,
            pageSize,
            totalCount
        });
    }

    // GET /api/events/5
    [HttpGet("{id:int}")]
    public async Task<IActionResult> GetById(int id)
    {
        var eventItem = await ReadableEvents()
            .Where(e => e.Id == id)
            .Select(e => new
            {
                e.Id,
                e.ClubId,
                ClubName = e.Club.Name,
                e.CampusLocationId,
                CampusLocationName = e.CampusLocation != null
                    ? e.CampusLocation.Name
                    : null,
                e.Title,
                e.Description,
                e.EventDate,
                e.Capacity,
                Occupied = e.Participants.AsQueryable()
                    .Count(ParticipationRules.HoldsSeat),
                Status = e.Status.ToString()
            })
            .FirstOrDefaultAsync();

        if (eventItem == null)
        {
            return NotFound(new
            {
                message = "Etkinlik bulunamadı."
            });
        }

        return Ok(eventItem);
    }

    // Taslakları yalnız yönetici ve etkinliğin kulüp yetkilisi görür;
    // diğerlerine listelenmez, kimliği bilinse de ayrıntısı açılmaz.
    private IQueryable<AnkuApp.Api.Models.Event> ReadableEvents()
    {
        var query = _context.Events.AsNoTracking();
        if (User.IsInRole("Yönetici"))
        {
            return query;
        }

        var managerId = User.IsInRole("Kulüp Yetkilisi")
            ? User.FindFirstValue(ClaimTypes.NameIdentifier)
            : null;

        return managerId == null
            ? query.Where(e => e.Status != EventStatus.Draft)
            : query.Where(e => e.Status != EventStatus.Draft ||
                e.Club.AuthorizedUserId == managerId);
    }

    [HttpPost]
    [ProducesResponseType(StatusCodes.Status201Created)]
    [Authorize(Roles = "Yönetici,Kulüp Yetkilisi")]
    public async Task<IActionResult> Create(
        [FromBody] EventUpsertRequest request)
    {
        // 1. Başlık kontrolü
        if (string.IsNullOrWhiteSpace(request.Title))
        {
            return BadRequest(new
            {
                message = "Etkinlik başlığı boş olamaz."
            });
        }

        // 2. Tarih kontrolü
        if (request.EventDate <= DateTimeOffset.UtcNow)
        {
            return BadRequest(new
            {
                message = "Etkinlik tarihi gelecekte olmalıdır."
            });
        }

        // 3. Durum kontrolü
        if (!Enum.TryParse<EventStatus>(
                request.Status, true, out var status)
            || !Enum.IsDefined(status))
        {
            return BadRequest(new
            {
                message = "Geçersiz etkinlik durumu."
            });
        }

        // 4. Kulüp kontrolü
        var club = await _context.Clubs
            .AsNoTracking()
            .FirstOrDefaultAsync(c => c.Id == request.ClubId);

        if (club == null)
        {
            return BadRequest(new
            {
                message = "Belirtilen kulüp bulunamadı."
            });
        }

        // 5. Kulüp yetkilisi yalnızca kendi kulübü için
        // etkinlik oluşturabilir.
        var userId = User.FindFirstValue(
            ClaimTypes.NameIdentifier);

        if (!User.IsInRole("Yönetici") &&
            (string.IsNullOrEmpty(userId) ||
            club.AuthorizedUserId != userId))
        {
            return Forbid();
        }

        // 6. Kampüs konumu kontrolü
        if (request.CampusLocationId.HasValue)
        {
            var locationExists = await _context
                .CampusLocations
                .AnyAsync(c =>
                    c.Id == request.CampusLocationId.Value);

            if (!locationExists)
            {
                return BadRequest(new
                {
                    message = "Kampüs konumu bulunamadı."
                });
            }
        }

        // 7. Etkinliği oluştur
        var eventItem = new AnkuApp.Api.Models.Event
        {
            ClubId = request.ClubId,
            CampusLocationId = request.CampusLocationId,
            Title = request.Title.Trim(),
            Description = request.Description?.Trim(),
            EventDate = request.EventDate.UtcDateTime,
            Capacity = request.Capacity,
            Status = status,
            StatusChangedAt = DateTime.UtcNow
        };

        _context.Events.Add(eventItem);
        await _context.SaveChangesAsync();

        // 8. Başarılı yanıt
        return CreatedAtAction(
            nameof(GetById),
            new { id = eventItem.Id },
            new
            {
                eventItem.Id,
                eventItem.ClubId,
                eventItem.CampusLocationId,
                eventItem.Title,
                eventItem.Description,
                eventItem.EventDate,
                eventItem.Capacity,
                Status = eventItem.Status.ToString()
            });
    }

    [HttpPut("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [Authorize(Roles = "Yönetici,Kulüp Yetkilisi")]
    public async Task<IActionResult> Update(
        int id,
        [FromBody] EventUpsertRequest request)
    {
        // Güncellenecek etkinliği bul; başvurularla çakışmaması için kilitle.
        await using var transaction = await _context.Database
            .BeginTransactionAsync();
        var eventItem = await _context.LockEventAsync(id);

        if (eventItem == null)
        {
            return NotFound(new
            {
                message = "Etkinlik bulunamadı."
            });
        }

        await _context.Entry(eventItem)
            .Reference(e => e.Club).LoadAsync();

        // Kulüp yetkilisi sadece kendi kulübünün
        // etkinliğini güncelleyebilir.
        var userId = User.FindFirstValue(
            ClaimTypes.NameIdentifier);

        if (!User.IsInRole("Yönetici"))
        {
            if (string.IsNullOrEmpty(userId) ||
                eventItem.Club.AuthorizedUserId != userId)
            {
                return Forbid();
            }

            // Başka kulübe etkinlik taşıyamaz.
            if (request.ClubId != eventItem.ClubId)
            {
                return Forbid();
            }
        }

        // Giriş verilerini doğrula.
        if (string.IsNullOrWhiteSpace(request.Title))
        {
            return BadRequest(new
            {
                message = "Etkinlik başlığı boş olamaz."
            });
        }

        if (request.EventDate <= DateTimeOffset.UtcNow)
        {
            return BadRequest(new
            {
                message = "Etkinlik tarihi gelecekte olmalıdır."
            });
        }

        if (!Enum.TryParse<EventStatus>(
                request.Status, true, out var status)
            || !Enum.IsDefined(status))
        {
            return BadRequest(new
            {
                message = "Geçersiz etkinlik durumu."
            });
        }

        // Gönderilen kulüp mevcut mu?
        var clubExists = await _context.Clubs
            .AnyAsync(c => c.Id == request.ClubId);

        if (!clubExists)
        {
            return BadRequest(new
            {
                message = "Belirtilen kulüp bulunamadı."
            });
        }

        // Kampüs konumu varsa doğrula.
        if (request.CampusLocationId.HasValue)
        {
            var locationExists = await _context
                .CampusLocations
                .AnyAsync(c =>
                    c.Id == request.CampusLocationId.Value);

            if (!locationExists)
            {
                return BadRequest(new
                {
                    message = "Kampüs konumu bulunamadı."
                });
            }
        }

        // Kontenjan, yer tutan başvuruların altına düşürülemez.
        var occupied = await _context.EventParticipants
            .Where(p => p.EventId == id)
            .CountAsync(ParticipationRules.HoldsSeat);

        if (request.Capacity < occupied)
        {
            return Conflict(new
            {
                message = $"Kontenjan, bekleyen ve onaylanan {occupied} başvurudan az olamaz."
            });
        }

        // Bilgileri güncelle.
        eventItem.ClubId = request.ClubId;
        eventItem.CampusLocationId =
            request.CampusLocationId;

        eventItem.Title = request.Title.Trim();
        eventItem.Description =
            request.Description?.Trim();

        eventItem.EventDate = request.EventDate.UtcDateTime;
        eventItem.Capacity = request.Capacity;
        if (eventItem.Status != status)
        {
            eventItem.Status = status;
            eventItem.StatusChangedAt = DateTime.UtcNow;
        }

        await _context.SaveChangesAsync();
        await transaction.CommitAsync();

        return NoContent();
    }

    [HttpDelete("{id:int}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [Authorize(Roles = "Yönetici,Kulüp Yetkilisi")]
    public async Task<IActionResult> Delete(int id)
    {
        // Silinecek etkinliği bul; başvurularla çakışmaması için kilitle.
        await using var transaction = await _context.Database
            .BeginTransactionAsync();
        var eventItem = await _context.LockEventAsync(id);

        if (eventItem == null)
        {
            return NotFound(new
            {
                message = "Etkinlik bulunamadı."
            });
        }

        await _context.Entry(eventItem)
            .Reference(e => e.Club).LoadAsync();

        // Kulüp yetkilisi yalnızca kendi kulübünün
        // etkinliğini silebilir.
        var userId = User.FindFirstValue(
            ClaimTypes.NameIdentifier);

        if (!User.IsInRole("Yönetici") &&
            (string.IsNullOrEmpty(userId) ||
            eventItem.Club.AuthorizedUserId != userId))
        {
            return Forbid();
        }

        // Bekleyen veya onaylanan başvurusu olan etkinlik silinmez.
        // Geri çekilen ve reddedilen başvurular etkinlikle birlikte silinir.
        var participants = await _context.EventParticipants
            .Where(p => p.EventId == id)
            .ToListAsync();

        if (participants.AsQueryable().Any(ParticipationRules.HoldsSeat))
        {
            return Conflict(new
            {
                message = "Bekleyen veya onaylanan başvurular olduğu için etkinlik silinemiyor."
            });
        }

        _context.EventParticipants.RemoveRange(participants);

        // Etkinliği PostgreSQL'den sil.
        _context.Events.Remove(eventItem);

        await _context.SaveChangesAsync();
        await transaction.CommitAsync();

        foreach (var participant in participants)
        {
            _documents.Delete(participant.DocumentPath);
        }

        return NoContent();
    }

}
