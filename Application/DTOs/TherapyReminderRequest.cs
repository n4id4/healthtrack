namespace Application.DTOs
{
    public class TherapyReminderRequest
    {
        public bool Enabled { get; set; }
        public string? Title { get; set; }
        public string? Message { get; set; }
        public string? Time { get; set; } // "HH:mm", prazno = zadano vrijeme
        public bool EmailEnabled { get; set; }
    }
}
