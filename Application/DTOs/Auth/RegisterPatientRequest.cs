using System.ComponentModel.DataAnnotations;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Application.DTOs.Auth;

/// <summary>Public registration details for a patient account.</summary>
public sealed record RegisterPatientRequest
{
    [Required, EmailAddress]
    public required string Email { get; init; }

    [Required, MinLength(6)]
    public required string Password { get; init; }

    [Required]
    public required string FirstName { get; init; }

    [Required]
    public required string LastName { get; init; }

    [Required]
    public required DateTime DateOfBirth { get; init; }

    public string? Address { get; init; }
    public string? PhoneNumber { get; init; }
    public string? Gender { get; init; }
    public string? EmergencyContact { get; init; }
    public string? BloodType { get; init; }

    [JsonExtensionData]
    public Dictionary<string, JsonElement>? AdditionalFields { get; init; }
}
