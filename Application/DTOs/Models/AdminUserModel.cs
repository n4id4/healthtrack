namespace Application.DTOs.Models
{
    public class AdminUserModel
    {
        public string Id { get; set; } = string.Empty;
        public string Email { get; set; } = string.Empty;
        public string FirstName { get; set; } = string.Empty;
        public string LastName { get; set; } = string.Empty;
        public string Role { get; set; } = string.Empty;
        public DateTime DateOfBirth { get; set; }
        public string? Address { get; set; }
        public string? PhoneNumber { get; set; }
        public bool IsActive { get; set; }
        public DateTime CreatedAt { get; set; }

        public string? Gender { get; set; }
        public string? EmergencyContact { get; set; }
        public string? BloodType { get; set; }

        public string? Specialization { get; set; }
        public string? Department { get; set; }
    }
}
