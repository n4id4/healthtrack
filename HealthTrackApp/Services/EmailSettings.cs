namespace API.Services;

public sealed class EmailSettings
{
    // "Smtp" or "Mailtrap"
    public string Provider { get; set; } = "Smtp";
    public SmtpSettings Smtp { get; set; } = new();
    public MailtrapSettings Mailtrap { get; set; } = new();
    public string FromAddress { get; set; } = string.Empty;
    public string FromName { get; set; } = "HealthTrack";

    public sealed class MailtrapSettings
    {
        public string ApiToken { get; set; } = string.Empty;
        public string Endpoint { get; set; } = "https://send.api.mailtrap.io/api/send";
    }

    public sealed class SmtpSettings
    {
        public string Host { get; set; } = string.Empty;
        public int Port { get; set; } = 587;
        public string Username { get; set; } = string.Empty;
        public string Password { get; set; } = string.Empty;
        public string Security { get; set; } = "StartTls";
    }
}
