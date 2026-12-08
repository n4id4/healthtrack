namespace API.Services;

public sealed class EmailSettings
{
    // "Smtp" or "Mailtrap"
    public string Provider { get; set; } = string.Empty;
    public SmtpSettings Smtp { get; set; } = new();
    public MailtrapSettings Mailtrap { get; set; } = new();
    public string FromAddress { get; set; } = string.Empty;
    public string FromName { get; set; } = string.Empty;

    public sealed class MailtrapSettings
    {
        public string ApiToken { get; set; } = string.Empty;
        public string Endpoint { get; set; } = string.Empty;
    }

    public sealed class SmtpSettings
    {
        public string Host { get; set; } = string.Empty;
        public int Port { get; set; }
        public string Username { get; set; } = string.Empty;
        public string Password { get; set; } = string.Empty;
        public string Security { get; set; } = string.Empty;
    }
}
