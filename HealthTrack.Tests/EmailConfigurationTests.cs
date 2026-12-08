using System.Net;
using API.Services;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;

namespace HealthTrack.Tests;

public class EmailConfigurationTests
{
    [Fact]
    public async Task Mailtrap_UsesConfiguredEndpointAndToken()
    {
        var handler = new RecordingHandler();
        using var client = new HttpClient(handler);
        var settings = new EmailSettings
        {
            FromAddress = "sender@example.com",
            FromName = "HealthTrack",
            Mailtrap = new EmailSettings.MailtrapSettings
            {
                ApiToken = "test-token",
                Endpoint = "https://example.com/send"
            }
        };
        var sender = new MailtrapEmailSender(client, Options.Create(settings),
            NullLogger<MailtrapEmailSender>.Instance);

        await sender.SendEmailAsync("recipient@example.com", "Subject", "Text", "Html", default);

        Assert.Equal("https://example.com/send", handler.Endpoint);
        Assert.Equal("Bearer", handler.Scheme);
        Assert.Equal("test-token", handler.Token);
    }

    [Fact]
    public async Task Mailtrap_RejectsMissingOrInsecureEndpoint()
    {
        var handler = new RecordingHandler();
        using var client = new HttpClient(handler);
        var settings = new EmailSettings
        {
            FromAddress = "sender@example.com",
            Mailtrap = new EmailSettings.MailtrapSettings { ApiToken = "test", Endpoint = "http://example.com" }
        };
        var sender = new MailtrapEmailSender(client, Options.Create(settings),
            NullLogger<MailtrapEmailSender>.Instance);

        await Assert.ThrowsAsync<InvalidOperationException>(() =>
            sender.SendEmailAsync("recipient@example.com", "Subject", "Text", "Html", default));
        Assert.Null(handler.Endpoint);
    }

    [Fact]
    public void RabbitMq_RequiresExplicitConnectionSettings()
    {
        var configuration = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["RabbitMQ:Host"] = "rabbitmq",
            ["RabbitMQ:Port"] = "5672",
            ["RabbitMQ:Username"] = "test"
        }).Build();

        Assert.Throws<InvalidOperationException>(() => AppointmentEmailQueue.CreateFactory(configuration));
        configuration["RabbitMQ:Password"] = "test";
        var factory = AppointmentEmailQueue.CreateFactory(configuration);
        Assert.Equal("rabbitmq", factory.HostName);
        Assert.Equal(5672, factory.Port);
    }

    private sealed class RecordingHandler : HttpMessageHandler
    {
        public string? Endpoint { get; private set; }
        public string? Scheme { get; private set; }
        public string? Token { get; private set; }

        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            Endpoint = request.RequestUri?.ToString();
            Scheme = request.Headers.Authorization?.Scheme;
            Token = request.Headers.Authorization?.Parameter;
            return Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK));
        }
    }
}
