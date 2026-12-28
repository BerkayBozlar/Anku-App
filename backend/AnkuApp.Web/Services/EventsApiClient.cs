using System.Globalization;

namespace AnkuApp.Web.Services;

/// <summary>Etkinlik liste ve ayrıntı yanıtı (docs/api-sozlesmesi.md).</summary>
public record EventDto(
    int Id,
    int ClubId,
    string? ClubName,
    int? CampusLocationId,
    string? CampusLocationName,
    string Title,
    string? Description,
    DateTimeOffset EventDate,
    int? Capacity,
    string Status,
    int Occupied = 0);

public record EventPage(List<EventDto> Items, int Page, int PageSize, int TotalCount)
{
    public int TotalPages => PageSize <= 0 ? 1 : Math.Max(1, (int)Math.Ceiling(TotalCount / (double)PageSize));
}

/// <summary>Etkinliğe yapılan başvuru.</summary>
public record ParticipantDto(
    int Id,
    string FullName,
    string? Email,
    string Status,
    string? Note,
    string? DocumentName,
    DateTimeOffset AppliedAt,
    DateTimeOffset? DecidedAt);

public record ParticipantPage(List<ParticipantDto> Items, int Page, int PageSize, int TotalCount, int Capacity, int Occupied)
{
    public int TotalPages => PageSize <= 0 ? 1 : Math.Max(1, (int)Math.Ceiling(TotalCount / (double)PageSize));
}

/// <param name="EventDate">UTC; JSON'a "Z" ile yazılması için <see cref="DateTimeKind.Utc"/> olmalı.</param>
public record EventRequest(
    int ClubId,
    int? CampusLocationId,
    string Title,
    string? Description,
    DateTime EventDate,
    int Capacity,
    string Status);

/// <param name="From">Bu andan (dahil) sonraki etkinlikler.</param>
/// <param name="To">Bu andan önceki etkinlikler.</param>
/// <param name="Descending">En yeni tarih önce.</param>
public record EventQuery(
    int Page = 1,
    int PageSize = 20,
    string? Search = null,
    int? ClubId = null,
    DateTimeOffset? From = null,
    DateTimeOffset? To = null,
    bool Descending = false);

/// <summary>AnkuApp.Api'nin <c>/api/events</c> uç noktalarını çağırır.</summary>
public class EventsApiClient(HttpClient http, ILogger<EventsApiClient> logger) : ApiClientBase(http, logger)
{
    public Task<ApiResult<EventPage>> ListAsync(EventQuery query, CancellationToken ct = default)
    {
        var parameters = new List<string>
        {
            $"page={query.Page}",
            $"pageSize={query.PageSize}"
        };
        if (!string.IsNullOrWhiteSpace(query.Search))
        {
            parameters.Add($"search={Uri.EscapeDataString(query.Search.Trim())}");
        }
        if (query.ClubId is int clubId)
        {
            parameters.Add($"clubId={clubId}");
        }
        if (query.From is DateTimeOffset from)
        {
            parameters.Add($"from={Utc(from)}");
        }
        if (query.To is DateTimeOffset to)
        {
            parameters.Add($"to={Utc(to)}");
        }
        if (query.Descending)
        {
            parameters.Add("order=desc");
        }

        return GetAsync<EventPage>("api/events?" + string.Join('&', parameters), ct);
    }

    public Task<ApiResult<EventDto>> GetAsync(int id, CancellationToken ct = default) =>
        GetAsync<EventDto>($"api/events/{id}", ct);

    public Task<ApiResult<EventDto>> CreateAsync(EventRequest request, CancellationToken ct = default) =>
        PostAsync<EventDto>("api/events", request, ct);

    public Task<ApiResult> UpdateAsync(int id, EventRequest request, CancellationToken ct = default) =>
        PutAsync($"api/events/{id}", request, ct);

    public Task<ApiResult> DeleteAsync(int id, CancellationToken ct = default) =>
        DeleteAsync($"api/events/{id}", ct);

    public Task<ApiResult<ParticipantPage>> ListParticipantsAsync(int id, string? status, int page, int pageSize, CancellationToken ct = default) =>
        GetAsync<ParticipantPage>($"api/events/{id}/participants?page={page}&pageSize={pageSize}" +
            (status is null ? "" : $"&status={Uri.EscapeDataString(status)}"), ct);

    public Task<ApiResult> DecideParticipantAsync(int id, int participantId, string status, CancellationToken ct = default) =>
        PutAsync($"api/events/{id}/participants/{participantId}", new { status }, ct);

    public Task<ApiResult<ApiFile>> GetParticipantDocumentAsync(int id, int participantId, CancellationToken ct = default) =>
        GetFileAsync($"api/events/{id}/participants/{participantId}/document", ct);

    // 2026-11-05T09:30:00Z
    private static string Utc(DateTimeOffset value) =>
        Uri.EscapeDataString(value.UtcDateTime.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", CultureInfo.InvariantCulture));
}
