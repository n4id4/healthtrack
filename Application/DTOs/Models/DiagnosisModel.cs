using System;

namespace Application.DTOs.Models
{
    public class DiagnosisModel
    {
        public int Id { get; set; }
        public string DiagnosisName { get; set; } = string.Empty;
        public string? Description { get; set; }
        public DateTime DiagnosedDate { get; set; }
        public bool IsActive { get; set; }
    }
}
