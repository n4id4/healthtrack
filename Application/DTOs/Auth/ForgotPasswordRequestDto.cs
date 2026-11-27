using System.ComponentModel.DataAnnotations;

namespace Application.DTOs.Auth;

/// <summary>Requests a password reset email without disclosing whether an account exists.</summary>
public sealed class ForgotPasswordRequestDto
{
    [Required, EmailAddress]
    public string Email { get; set; } = string.Empty;
}
