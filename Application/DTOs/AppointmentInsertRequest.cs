using System;

namespace Application.DTOs
{
    public class AppointmentInsertRequest
    {
        public DateTime AppointmentDate { get; set; }
        public string AppointmentType { get; set; } = "Kontrola";
        public string? Location { get; set; }
        public string? Notes { get; set; }
    }
}
