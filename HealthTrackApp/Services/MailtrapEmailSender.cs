using System.Net.Http.Headers;
using System.Net.Http.Json;
using Microsoft.Extensions.Options;

namespace API.Services;

public sealed class MailtrapEmailSender(
    HttpClient httpClient,
    IOptions<EmailSettings> options,
    ILogger<MailtrapEmailSender> logger) : IEmailSender
{
    public async Task SendEmailAsync(
        string to,
        string subject,
        string textBody,
        string htmlBody,
        CancellationToken cancellationToken)
    {
        var settings = options.Value;
        if (string.IsNullOrWhiteSpace(settings.Mailtrap.ApiToken) ||
            string.IsNullOrWhiteSpace(settings.FromAddress) ||
            !Uri.TryCreate(settings.Mailtrap.Endpoint, UriKind.Absolute, out var endpoint) ||
            endpoint.Scheme != Uri.UriSchemeHttps)
        {
            throw new InvalidOperationException(
                "Mailtrap requires Email:Mailtrap:ApiToken, Email:FromAddress and an HTTPS Email:Mailtrap:Endpoint.");
        }

        var payload = new
        {
            from = new { email = settings.FromAddress, name = settings.FromName },
            to = new[] { new { email = to } },
            subject,
            text = textBody,
            html = htmlBody,
            category = "HealthTrack"
        };

        using var request = new HttpRequestMessage(HttpMethod.Post, settings.Mailtrap.Endpoint)
        {
            Content = JsonContent.Create(payload)
        };
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", settings.Mailtrap.ApiToken);

        try
        {
            using var response = await httpClient.SendAsync(request, cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                var body = await response.Content.ReadAsStringAsync(cancellationToken);
                logger.LogError(
                    "Mailtrap returned {StatusCode}: {Body}",
                    (int)response.StatusCode,
                    body);
                throw new EmailDeliveryException(
                    "The email could not be delivered through Mailtrap.",
                    new HttpRequestException($"Mailtrap status {(int)response.StatusCode}"));
            }
        }
        catch (Exception exception) when (
            exception is HttpRequestException or TaskCanceledException &&
            !cancellationToken.IsCancellationRequested)
        {
            logger.LogError(exception, "Mailtrap request failed.");
            throw new EmailDeliveryException(
                "The email could not be delivered through Mailtrap.",
                exception);
        }
    }
}
