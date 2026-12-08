using System.ComponentModel.DataAnnotations;

namespace Application.DTOs;

/// <summary>Medication catalog details supplied by an administrator or doctor.</summary>
public sealed record MedicationRequest
{
    [Required, StringLength(200)]
    public string Name { get; init; } = string.Empty;
    [StringLength(4000)]
    public string? Description { get; init; }
    [StringLength(4000)]
    public string? SideEffects { get; init; }
    [StringLength(200)]
    public string? Dosage { get; init; }
}

/// <summary>Medication in the catalog and whether it is used by a therapy.</summary>
public sealed record MedicationResponse(
    int Id, string Name, string? Description, string? SideEffects, string? Dosage, bool IsUsed);
