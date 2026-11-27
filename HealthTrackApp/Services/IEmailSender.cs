namespace API.Services;

public interface IEmailSender
{
    Task SendEmailAsync(
        string to,
        string subject,
        string textBody,
        string htmlBody,
        CancellationToken cancellationToken);
}
