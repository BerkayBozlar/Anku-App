namespace AnkuApp.Api.Participation;

/// <summary>
/// Başvuru belgelerini web kökünün dışındaki bir klasörde rastgele adla saklar.
/// Dosyalara yalnız yetki kontrolü yapan API uç noktasından ulaşılır.
/// </summary>
public class ParticipationDocumentStore(
    IConfiguration configuration, IHostEnvironment environment, ILogger<ParticipationDocumentStore> logger)
{
    private readonly string _root = Path.GetFullPath(
        configuration["Participation:DocumentsPath"] is { Length: > 0 } path
            ? path
            : Path.Combine("App_Data", "participation-documents"),
        environment.ContentRootPath);

    public async Task<string> SaveAsync(byte[] content, string extension, CancellationToken ct)
    {
        Directory.CreateDirectory(_root);
        var name = Guid.NewGuid().ToString("N") + extension;
        await File.WriteAllBytesAsync(FullPath(name), content, ct);
        return name;
    }

    public FileStream? OpenRead(string name)
    {
        try { return File.OpenRead(FullPath(name)); }
        catch (Exception ex) when (ex is FileNotFoundException or DirectoryNotFoundException)
        {
            logger.LogWarning("Başvuru belgesi diskte bulunamadı: {Name}", name);
            return null;
        }
    }

    /// <summary>Silinemeyen dosya isteği başarısız yapmaz; veritabanı kaydı zaten değişmiştir.</summary>
    public void Delete(string? name)
    {
        if (name is null) return;
        try { File.Delete(FullPath(name)); }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            logger.LogWarning(ex, "Başvuru belgesi silinemedi: {Name}", name);
        }
    }

    private string FullPath(string name) => Path.Combine(_root, Path.GetFileName(name));
}
