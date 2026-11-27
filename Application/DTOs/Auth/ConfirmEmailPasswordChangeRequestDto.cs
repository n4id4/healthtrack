  using System.ComponentModel.DataAnnotations;

namespace Application.DTOs.Auth;

/// <summary>Confirms an authenticated password change using an emailed verification code.</summary>
public sealed class ConfirmEmailPasswordChangeRequestDto
{
    [Required, RegularExpression(@"^\d{8}$")]
    public string Code { get; set; } = string.Empty;

    [Required, MinLength(6)]
    public string NewPassword { get; set; } = string.Empty;
}
