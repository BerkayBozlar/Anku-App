
using AnkuApp.Api.Models;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;

namespace AnkuApp.Api.Data;

public class AppDbContext : IdentityDbContext<ApplicationUser>
{
    public AppDbContext(DbContextOptions<AppDbContext> options)
        : base(options)
    {
    }

    public DbSet<Club> Clubs => Set<Club>();

    public DbSet<ClubFollower> ClubFollowers => Set<ClubFollower>();

    public DbSet<Event> Events => Set<Event>();

    public DbSet<EventParticipant> EventParticipants => Set<EventParticipant>();

    public DbSet<Announcement> Announcements => Set<Announcement>();
    public DbSet<MealMenu> MealMenus => Set<MealMenu>();
    public DbSet<ContentSyncState> ContentSyncStates => Set<ContentSyncState>();
    public DbSet<AcademicCalendarEntry> AcademicCalendarEntries => Set<AcademicCalendarEntry>();

    public DbSet<CampusLocation> CampusLocations
        => Set<CampusLocation>();

    /// <summary>
    /// Etkinlik satırını işlem bitene kadar kilitler; aynı etkinliğin başvuruları,
    /// kontenjan değişikliği ve silinmesi sıraya girer. Açık bir transaction gerekir.
    /// </summary>
    public async Task<Event?> LockEventAsync(int id, CancellationToken ct = default) =>
        (await Events.FromSql($"""SELECT * FROM "Events" WHERE "Id" = {id} FOR UPDATE""").ToListAsync(ct)).SingleOrDefault();

    protected override void OnModelCreating(ModelBuilder builder)
    {
        base.OnModelCreating(builder);

        builder.Entity<AcademicCalendarEntry>(entity =>
        {
            entity.Property(e => e.AcademicYear).HasMaxLength(9).IsRequired();
            entity.Property(e => e.Scope).HasMaxLength(200).IsRequired();
            entity.Property(e => e.Term).HasMaxLength(10).IsRequired();
            entity.Property(e => e.Title).HasMaxLength(400).IsRequired();
            entity.Property(e => e.Description).HasMaxLength(2000);
            entity.Property(e => e.SourceName).HasMaxLength(150).IsRequired();
            entity.Property(e => e.SourceUrl).HasMaxLength(2000).IsRequired();
            entity.Property(e => e.UniqueKey).HasMaxLength(64).IsRequired();
            entity.HasIndex(e => e.UniqueKey).IsUnique();
            entity.HasIndex(e => new { e.AcademicYear, e.StartDate });
            entity.HasIndex(e => new { e.AcademicYear, e.Scope, e.Term, e.Title, e.StartDate, e.EndDate }).IsUnique();
            entity.ToTable(t => t.HasCheckConstraint("CK_AcademicCalendarEntries_DateRange", "\"EndDate\" >= \"StartDate\""));
        });

        builder.Entity<Announcement>(entity =>
        {
            entity.Property(a => a.Title).HasMaxLength(300).IsRequired();
            entity.Property(a => a.Summary).HasMaxLength(4000);
            entity.Property(a => a.SourceName).HasMaxLength(150).IsRequired();
            entity.Property(a => a.SourceUrl).HasMaxLength(2000).IsRequired();
            entity.Property(a => a.UniqueKey).HasMaxLength(64).IsRequired();
            entity.HasIndex(a => a.UniqueKey).IsUnique();
            entity.HasIndex(a => a.PublishedAt);
        });
        builder.Entity<MealMenu>(entity =>
        {
            entity.Property(m => m.SourceName).HasMaxLength(150).IsRequired();
            entity.Property(m => m.SourceUrl).HasMaxLength(2000).IsRequired();
            entity.HasIndex(m => m.MenuDate).IsUnique();
        });
        builder.Entity<ContentSyncState>(entity =>
        {
            entity.Property(s => s.Id).HasMaxLength(30);
            entity.Property(s => s.LastError).HasMaxLength(1000);
        });

        builder.Entity<CampusLocation>(entity =>
        {
            entity.Property(c => c.Name).HasMaxLength(150).IsRequired();
            entity.Property(c => c.Campus).HasMaxLength(50).IsRequired();
            entity.Property(c => c.Type).HasMaxLength(30);
            entity.Property(c => c.Description).HasMaxLength(500);
            entity.Property(c => c.WheelchairAccess).HasMaxLength(10).HasDefaultValue("Unknown").IsRequired();
            entity.Property(c => c.AccessibilityInfo).HasMaxLength(500);
            entity.Property(c => c.SourceUrl).HasMaxLength(500);
            entity.HasIndex(c => new { c.Campus, c.Name }).IsUnique();
        });

        builder.Entity<Event>(entity =>
        {
            entity.Property(e => e.Title)
                .IsRequired()
                .HasMaxLength(200);

            entity.Property(e => e.Description)
                .HasMaxLength(2000);

            entity.Property(e => e.Status)
                .HasConversion<string>()
                .HasMaxLength(20);

            entity.HasOne(e => e.Club)
                .WithMany(c => c.Events)
                .HasForeignKey(e => e.ClubId)
                .OnDelete(DeleteBehavior.Restrict);

            entity.HasOne(e => e.CampusLocation)
                .WithMany(c => c.Events)
                .HasForeignKey(e => e.CampusLocationId)
                .OnDelete(DeleteBehavior.SetNull);

            entity.HasIndex(e => e.EventDate);
        });

        builder.Entity<ClubFollower>(entity =>
        {
            entity.HasKey(f => new { f.ClubId, f.UserId });
            entity.HasOne(f => f.Club).WithMany(c => c.Followers)
                .HasForeignKey(f => f.ClubId).OnDelete(DeleteBehavior.Cascade);
            entity.HasOne(f => f.User).WithMany()
                .HasForeignKey(f => f.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        builder.Entity<EventParticipant>(entity =>
        {
            entity.Property(p => p.Status).HasConversion<string>().HasMaxLength(20);
            entity.Property(p => p.Note).HasMaxLength(500);
            entity.Property(p => p.DocumentPath).HasMaxLength(100);
            entity.Property(p => p.DocumentName).HasMaxLength(150);
            // Bir öğrencinin aynı etkinliğe tek kaydı olur
            entity.HasIndex(p => new { p.EventId, p.UserId }).IsUnique();
            entity.HasOne(p => p.Event).WithMany(e => e.Participants)
                .HasForeignKey(p => p.EventId).OnDelete(DeleteBehavior.Restrict);
            entity.HasOne(p => p.User).WithMany()
                .HasForeignKey(p => p.UserId).OnDelete(DeleteBehavior.Cascade);
        });
    }
}
