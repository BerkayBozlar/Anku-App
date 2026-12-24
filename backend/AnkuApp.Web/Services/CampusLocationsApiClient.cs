namespace AnkuApp.Web.Services;

/// <summary><c>GET /api/campus-locations</c> öğesinin portalda kullanılan alanları.</summary>
public record CampusLocationDto(int Id, string Name, string Campus);

public record CampusLocationList(List<CampusLocationDto> Items, int TotalCount);

/// <summary>AnkuApp.Api'nin <c>/api/campus-locations</c> uç noktalarını çağırır.</summary>
public class CampusLocationsApiClient(HttpClient http, ILogger<CampusLocationsApiClient> logger) : ApiClientBase(http, logger)
{
    public Task<ApiResult<CampusLocationList>> ListAsync(CancellationToken ct = default) =>
        GetAsync<CampusLocationList>("api/campus-locations", ct);
}
