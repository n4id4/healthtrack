using System.ComponentModel.DataAnnotations;

namespace Application.DTOs.Auth
{
    public class SetPasswordRequestDto
    {
        [Required(ErrorMessage = "UserId je obavezan")]
        public string UserId { get; set; } = string.Empty;

        [Required(ErrorMessage = "Lozinka je obavezna")]
        [MinLength(6, ErrorMessage = "Lozinka mora imati najmanje 6 karaktera")]
        public string NewPassword { get; set; } = string.Empty;
    }
}
