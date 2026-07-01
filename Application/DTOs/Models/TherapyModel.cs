using System;

namespace Application.DTOs.Models
{
    public class TherapyModel
    {
        public int Id { get; set; }
        public string TherapyName { get; set; } = string.Empty;
        public string? Instructions { get; set; }
        public DateTime StartDate { get; set; }
        public bool IsActive { get; set; }
    }
}
