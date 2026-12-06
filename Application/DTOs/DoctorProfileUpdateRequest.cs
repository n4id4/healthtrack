using System.ComponentModel.DataAnnotations;

namespace Application.DTOs
{
    public class DoctorProfileUpdateRequest
    {
        [Required]
        public string FirstName { get; set; } = string.Empty;

        [Required]
        public string LastName { get; set; } = string.Empty;

        public DateTime DateOfBirth { get; set; }
        public string? Address { get; set; }
        public string? PhoneNumber { get; set; }
        public string Specialization { get; set; } = string.Empty;
        public string Department { get; set; } = string.Empty;
    }
}
