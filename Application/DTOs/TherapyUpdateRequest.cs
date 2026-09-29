using System;
using Domain.Entities;

namespace Application.DTOs
{
    public class TherapyUpdateRequest
    {
        public string TherapyName { get; set; } = string.Empty;
        public string? Instructions { get; set; }
        public string? Frequency { get; set; }
        public DiseaseType DiseaseType { get; set; } = DiseaseType.Other;
        public DateTime? StartDate { get; set; }
        public DateTime? EndDate { get; set; }
        public bool IsActive { get; set; } = true;
    }
}
