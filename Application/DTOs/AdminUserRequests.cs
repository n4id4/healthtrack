using System.ComponentModel.DataAnnotations;

namespace Application.DTOs
{
    public class AdminUserUpdateRequest
    {
        [Required(ErrorMessage = "Ime je obavezno")]
        public string FirstName { get; set; } = string.Empty;

        [Required(ErrorMessage = "Prezime je obavezno")]
        public string LastName { get; set; } = string.Empty;

        public DateTime DateOfBirth { get; set; }
        public string? Address { get; set; }
        public string? PhoneNumber { get; set; }
        public bool IsActive { get; set; } = true;

        [MinLength(6, ErrorMessage = "Lozinka mora imati najmanje 6 karaktera")]
        public string? NewPassword { get; set; }

        public string? Gender { get; set; }
        public string? EmergencyContact { get; set; }
        public string? BloodType { get; set; }

        public string? Specialization { get; set; }
        public string? Department { get; set; }
    }
}
