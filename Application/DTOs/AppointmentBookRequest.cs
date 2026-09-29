namespace Application.DTOs
{
    public class AppointmentBookRequest
    {
        public string? DoctorId { get; set; }
        public string? PatientId { get; set; }
        public DateTime AppointmentDate { get; set; }
        public string AppointmentType { get; set; } = "Kontrola";
        public string? Location { get; set; }
        public string? Notes { get; set; }
    }
}
