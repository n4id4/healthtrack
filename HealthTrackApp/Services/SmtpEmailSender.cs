using MailKit;
using MailKit.Net.Smtp;
using MailKit.Security;
using Microsoft.Extensions.Options;
using MimeKit;
using System.Net.Sockets;

namespace API.Services;

public sealed class SmtpEmailSender(IOptions<EmailSettings> options, ILogger<SmtpEmailSender> logger) : IEmailSender
{
    public async Task SendEmailAsync(
        string to,
        string subject,
        string textBody,
        string htmlBody,
        CancellationToken cancellationToken)
    {
        var settings = options.Value;
        if (string.IsNullOrWhiteSpace(settings.Smtp.Host) ||
            settings.Smtp.Port is < 1 or > 65535 ||
            string.IsNullOrWhiteSpace(settings.FromAddress) ||
            (string.IsNullOrWhiteSpace(settings.Smtp.Username) !=
             string.IsNullOrWhiteSpace(settings.Smtp.Password)))
        {
            throw new InvalidOperationException(
                "SMTP is not fully configured. Set Email:Smtp:Host, Email:Smtp:Port, " +
                "Email:FromAddress, and both SMTP credentials when authentication is required.");
        }

        if (!Enum.TryParse<SecureSocketOptions>(
                settings.Smtp.Security,
                ignoreCase: true,
                out var security) ||
            security is not (SecureSocketOptions.StartTls or SecureSocketOptions.SslOnConnect))
        {
            throw new InvalidOperationException(
                "Email:Smtp:Security must be StartTls or SslOnConnect.");
        }

        if (!MailboxAddress.TryParse(settings.FromAddress, out var fromAddress) ||
            !MailboxAddress.TryParse(to, out var toAddress))
        {
            throw new InvalidOperationException(
                "Email:FromAddress and the recipient must be valid email addresses.");
        }

        var message = new MimeMessage();
        message.From.Add(new MailboxAddress(settings.FromName, fromAddress.Address));
        message.To.Add(toAddress);
        message.Subject = subject;
        message.Body = new BodyBuilder
        {
            TextBody = textBody,
            HtmlBody = htmlBody
        }.ToMessageBody();

        using var client = new SmtpClient
        {
            Timeout = 15_000,

        };

        try
        {
            await client.ConnectAsync(
                settings.Smtp.Host,
                settings.Smtp.Port,
                SecureSocketOptions.Auto,
                cancellationToken);

            if (!string.IsNullOrWhiteSpace(settings.Smtp.Username))
            {
                await client.AuthenticateAsync(
                    settings.Smtp.Username,
                    settings.Smtp.Password,
                    cancellationToken);
            }

            await client.SendAsync(message, cancellationToken);
            await client.DisconnectAsync(true, cancellationToken);
        }
        catch (Exception exception) when (
            exception is SmtpCommandException or
                SmtpProtocolException or
                IOException or
            SocketException or
            TimeoutException or
            MailKit.Security.AuthenticationException or
                System.Security.Authentication.AuthenticationException)
        {
            throw new EmailDeliveryException(
                "The email could not be delivered through the configured SMTP server.",
                exception);
        }
    }
}
