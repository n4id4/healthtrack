namespace Application.DTOs.Models
{
    public class DoctorLookupModel
    {
        public string DoctorId { get; set; } = string.Empty;
        public string FullName { get; set; } = string.Empty;
        public string? Specialization { get; set; }
    }
}
