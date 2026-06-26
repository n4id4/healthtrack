using System;

namespace Application.DTOs
{
    public class DiagnosisInsertRequest
    {
        public string DiagnosisName { get; set; } = string.Empty;
        public string? Description { get; set; }
        public DateTime? DiagnosedDate { get; set; }
        public string? PrescribedBy { get; set; }
        public bool IsActive { get; set; } = true;
    }
}
