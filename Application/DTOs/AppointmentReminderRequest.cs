namespace Application.DTOs
{
    public sealed class AppointmentReminderRequest
    {
        public string? Message { get; set; }
        public bool SendEmail { get; set; }
    }
}
