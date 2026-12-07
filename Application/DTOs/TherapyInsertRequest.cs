using System;
using Domain.Entities;

namespace Application.DTOs
{
    public class TherapyInsertRequest
    {
        public string TherapyName { get; set; } = string.Empty;
        public string? Dosage { get; set; }
        public string? Instructions { get; set; }
        public string? MedicationInfo { get; set; }
        public string? SideEffects { get; set; }
        public string? ReminderTitle { get; set; }
        public string? ReminderMessage { get; set; }
        public string? ReminderTime { get; set; }
        public bool ReminderEmailEnabled { get; set; }
        public string? Frequency { get; set; }
        public DiseaseType DiseaseType { get; set; } = DiseaseType.Other;
        public DateTime? StartDate { get; set; }
        public DateTime? EndDate { get; set; }
        public bool IsActive { get; set; } = true;
    }
}
