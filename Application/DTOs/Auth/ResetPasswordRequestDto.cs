using System.ComponentModel.DataAnnotations;

namespace Application.DTOs.Auth;

/// <summary>Resets an account password using the emailed verification code.</summary>
public sealed class ResetPasswordRequestDto
{
    [Required, EmailAddress]
    public string Email { get; set; } = string.Empty;

    [Required, RegularExpression(@"^\d{8}$")]
    public string Code { get; set; } = string.Empty;

    [Required, MinLength(6)]
    public string NewPassword { get; set; } = string.Empty;
}
