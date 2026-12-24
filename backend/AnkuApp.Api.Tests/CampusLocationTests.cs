using System.ComponentModel.DataAnnotations;
using AnkuApp.Api.Content;
using AnkuApp.Api.Contracts;
using AnkuApp.Api.Migrations;

namespace AnkuApp.Api.Tests;

public class CampusLocationTests
{
    [Theory]
    [InlineData("KÜTÜPHANE")]
    [InlineData("kütüphane")]
    [InlineData("kutuphane")]
    [InlineData("öğrenme kütüp")]
    [InlineData("  FAKÜLTESİ   ogrenme ")]
    public void Search_ignores_case_and_Turkish_letters(string search) =>
        Assert.True(CampusLocationRules.Matches(search, "Tandoğan Öğrenme Merkezi", "Fen Fakültesi kütüphanesi"));

    [Theory]
    [InlineData("Işık", "isik")]
    [InlineData("IŞIK", "ışık")]
    [InlineData("İstatistik", "istatistik")]
    [InlineData("ISTATISTIK", "İSTATİSTİK")]
    public void Dotted_and_dotless_i_are_the_same_in_search(string first, string second) =>
        Assert.Equal(CampusLocationRules.Fold(first), CampusLocationRules.Fold(second));

    [Fact]
    public void Every_search_word_must_match_and_missing_description_is_allowed()
    {
        Assert.False(CampusLocationRules.Matches("fen eczacılık", "Fen Fakültesi A Blok", null));
        Assert.True(CampusLocationRules.Matches("fen a blok", "Fen Fakültesi A Blok", null));
    }

    [Fact]
    public void Valid_request_is_accepted() => Assert.Empty(Errors(Request()));

    public static TheoryData<string, Action<CampusLocationRequest>> InvalidRequests => new()
    {
        { nameof(CampusLocationRequest.Name), r => r.Name = " " },
        { nameof(CampusLocationRequest.Name), r => r.Name = new string('a', 151) },
        { nameof(CampusLocationRequest.Campus), r => r.Campus = "" },
        { nameof(CampusLocationRequest.Type), r => r.Type = "Bina" },
        { nameof(CampusLocationRequest.WheelchairAccess), r => r.WheelchairAccess = "Belki" },
        { nameof(CampusLocationRequest.Latitude), r => r.Latitude = null },
        { nameof(CampusLocationRequest.Longitude), r => r.Longitude = null },
        { nameof(CampusLocationRequest.Latitude), r => (r.Latitude, r.Longitude) = (r.Longitude, r.Latitude) },
        { nameof(CampusLocationRequest.SourceUrl), r => r.SourceUrl = "javascript:alert(1)" },
        { nameof(CampusLocationRequest.Description), r => r.Description = new string('a', 501) }
    };

    [Theory, MemberData(nameof(InvalidRequests), DisableDiscoveryEnumeration = true)]
    public void Invalid_request_reports_the_field(string field, Action<CampusLocationRequest> change)
    {
        var request = Request();
        change(request);
        Assert.Contains(Errors(request), e => e.MemberNames.Contains(field));
    }

    [Fact]
    public void Seeded_Tandogan_locations_are_valid_unique_and_inside_the_campus()
    {
        Assert.Equal(TandoganLocations.All.Length, TandoganLocations.All.Select(l => l.Name).Distinct().Count());
        Assert.Equal(TandoganLocations.All.Length, TandoganLocations.All.Select(l => l.OsmElement).Distinct().Count());
        Assert.All(TandoganLocations.All, l =>
        {
            Assert.Empty(Errors(new CampusLocationRequest
            {
                Name = l.Name, Type = l.Type, Description = l.Description, Latitude = l.Latitude,
                Longitude = l.Longitude, WheelchairAccess = l.WheelchairAccess, SourceUrl = l.SourceUrl
            }));
            // OpenStreetMap'teki yerleşke sınırını çevreleyen dikdörtgen (way/473918543)
            Assert.InRange(l.Latitude, 39.93367, 39.93972);
            Assert.InRange(l.Longitude, 32.82402, 32.83617);
        });
    }

    private static CampusLocationRequest Request() => new()
    {
        Name = "Örnek Bina", Type = "Academic", Latitude = 39.9365, Longitude = 32.8305
    };

    private static List<ValidationResult> Errors(CampusLocationRequest request)
    {
        var errors = new List<ValidationResult>();
        Validator.TryValidateObject(request, new ValidationContext(request), errors, validateAllProperties: true);
        return errors;
    }
}
