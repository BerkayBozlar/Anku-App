using System.ComponentModel.DataAnnotations;
using AnkuApp.Api.Models;

namespace AnkuApp.Api.Contracts;

public sealed class ParticipationRequest
{
    [MaxLength(500, ErrorMessage = "Not en fazla 500 karakter olabilir.")]
    public string? Note { get; set; }
}

public sealed class ParticipationDecisionRequest : IValidatableObject
{
    [Required(ErrorMessage = "Karar zorunludur.")]
    public string Status { get; set; } = "";

    public ParticipationStatus Decision =>
        Status == nameof(ParticipationStatus.Approved) ? ParticipationStatus.Approved : ParticipationStatus.Rejected;

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (Status is not (nameof(ParticipationStatus.Approved) or nameof(ParticipationStatus.Rejected)))
            yield return new("Karar Approved veya Rejected olmalıdır.", [nameof(Status)]);
    }
}
