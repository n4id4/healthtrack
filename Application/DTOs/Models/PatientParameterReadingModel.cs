using System;

namespace Application.DTOs.Models
{
    public class PatientParameterReadingModel
    {
        public string ParameterKey { get; set; } = string.Empty;
        public decimal Value { get; set; }
        public DateTime RecordedAt { get; set; }
    }
}