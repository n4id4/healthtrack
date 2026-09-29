using System;
using Domain.Entities;

namespace Application.DTOs.Models
{
    public class PatientTherapyModel
    {
        public int Id { get; set; }
        public string TherapyName { get; set; } = string.Empty;
        public string? Instructions { get; set; }
        public string? Frequency { get; set; }
        public DiseaseType DiseaseType { get; set; }
        public DateTime StartDate { get; set; }
        public DateTime? EndDate { get; set; }
        public bool IsActive { get; set; }
        public bool TakenToday { get; set; }
    }
}
