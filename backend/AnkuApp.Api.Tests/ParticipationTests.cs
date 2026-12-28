using System.ComponentModel.DataAnnotations;
using AnkuApp.Api.Contracts;
using AnkuApp.Api.Models;
using AnkuApp.Api.Participation;

namespace AnkuApp.Api.Tests;

public class ParticipationTests
{
    private static readonly DateTime Now = new(2026, 12, 28, 12, 0, 0, DateTimeKind.Utc);
    private static readonly byte[] Pdf = "%PDF-1.7"u8.ToArray();
    private static readonly byte[] Png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    private static readonly byte[] Jpg = [0xFF, 0xD8, 0xFF, 0xE0];

    [Theory]
    [InlineData(ParticipationStatus.Pending, true)]
    [InlineData(ParticipationStatus.Approved, true)]
    [InlineData(ParticipationStatus.Rejected, false)]
    [InlineData(ParticipationStatus.Cancelled, false)]
    public void Only_pending_and_approved_applications_hold_a_seat(ParticipationStatus status, bool expected) =>
        Assert.Equal(expected, ParticipationRules.HoldsSeat.Compile()(new EventParticipant { Status = status }));

    [Theory]
    [InlineData(EventStatus.Published, 1, true)]
    [InlineData(EventStatus.Published, 0, false)]
    [InlineData(EventStatus.Published, -1, false)]
    [InlineData(EventStatus.Cancelled, 1, false)]
    [InlineData(EventStatus.Draft, 1, false)]
    public void Only_upcoming_published_events_are_open(EventStatus status, int minutes, bool open) =>
        Assert.Equal(open, ParticipationRules.ClosedReason(new Event { Status = status, EventDate = Now.AddMinutes(minutes) }, Now) is null);

    [Theory]
    [InlineData(null, true)]
    [InlineData(ParticipationStatus.Cancelled, true)]
    [InlineData(ParticipationStatus.Pending, false)]
    [InlineData(ParticipationStatus.Approved, false)]
    [InlineData(ParticipationStatus.Rejected, false)]
    public void Only_withdrawn_applications_can_be_repeated(ParticipationStatus? status, bool allowed) =>
        Assert.Equal(allowed, ParticipationRules.ReapplyBlockedReason(status) is null);

    public static TheoryData<string, byte[], string?> Documents => new()
    {
        { "belge.pdf", Pdf, ".pdf" },
        { "BELGE.PDF", Pdf, ".pdf" },
        { "foto.png", Png, ".png" },
        { "foto.jpeg", Jpg, ".jpg" },
        { "foto.jpg", Png, null },
        { "belge.pdf", "<html>"u8.ToArray(), null },
        { "sayfa.html", Pdf, null },
        { "belge", Pdf, null },
        { "belge.pdf", [], null }
    };

    [Theory, MemberData(nameof(Documents))]
    public void Document_type_needs_matching_extension_and_content(string name, byte[] content, string? expected) =>
        Assert.Equal(expected, ParticipationRules.DocumentExtension(name, content));

    [Theory]
    [InlineData("../../etc/öğrenci belgesi.pdf", "öğrenci belgesi.pdf")]
    [InlineData("C:\\belgeler\\transkript.pdf", "transkript.pdf")]
    [InlineData("a\r\nb.pdf", "ab.pdf")]
    public void Document_name_has_no_path_or_control_characters(string name, string expected) =>
        Assert.Equal(expected, ParticipationRules.CleanDocumentName(name));

    [Fact]
    public void Long_document_name_is_shortened_but_keeps_its_extension()
    {
        var name = ParticipationRules.CleanDocumentName(new string('a', 300) + ".pdf");
        Assert.Equal(ParticipationRules.MaxDocumentNameLength, name.Length);
        Assert.EndsWith(".pdf", name);
    }

    [Theory]
    [InlineData("Approved", true)]
    [InlineData("Rejected", true)]
    [InlineData("Pending", false)]
    [InlineData("Cancelled", false)]
    [InlineData("1", false)]
    [InlineData("", false)]
    public void Decision_is_approve_or_reject(string status, bool valid) =>
        Assert.Equal(valid, IsValid(new ParticipationDecisionRequest { Status = status }));

    [Theory]
    [InlineData(500, true)]
    [InlineData(501, false)]
    public void Note_length_is_limited(int length, bool valid) =>
        Assert.Equal(valid, IsValid(new ParticipationRequest { Note = new string('a', length) }));

    private static bool IsValid(object request) =>
        Validator.TryValidateObject(request, new ValidationContext(request), null, validateAllProperties: true);
}
