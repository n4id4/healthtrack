using System;

namespace Application.DTOs
{
    public class TherapyInsertRequest
    {
        public string TherapyName { get; set; } = string.Empty;
        public string? Instructions { get; set; }
        public DateTime? StartDate { get; set; }
        public bool IsActive { get; set; } = true;
    }
}
