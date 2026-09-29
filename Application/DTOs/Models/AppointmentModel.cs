using System;

namespace Application.DTOs.Models
{
    public class AppointmentModel
    {
        public int Id { get; set; }
        public DateTime AppointmentDate { get; set; }
        public string AppointmentType { get; set; } = string.Empty;
        public string Status { get; set; } = string.Empty;
        public string? Location { get; set; }
        public string? Notes { get; set; }
        public string? DoctorName { get; set; }
        public string? PatientName { get; set; }
    }
}
