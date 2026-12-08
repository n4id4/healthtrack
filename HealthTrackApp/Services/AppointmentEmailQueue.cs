using System.Text;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using RabbitMQ.Client;

namespace API.Services;

public static class AppointmentEmailQueue
{
    public const string Name = "healthtrack.appointment-email.v1";

    public static ConnectionFactory CreateFactory(IConfiguration configuration)
    {
        var host = configuration["RabbitMQ:Host"];
        var username = configuration["RabbitMQ:Username"];
        var password = configuration["RabbitMQ:Password"];
        if (string.IsNullOrWhiteSpace(host) || string.IsNullOrWhiteSpace(username) ||
            string.IsNullOrWhiteSpace(password) ||
            !int.TryParse(configuration["RabbitMQ:Port"], out var port) || port is < 1 or > 65535)
            throw new InvalidOperationException("RabbitMQ host, port, username and password must be configured.");
        return new ConnectionFactory
        {
            HostName = host,
            Port = port,
            UserName = username,
            Password = password,
            AutomaticRecoveryEnabled = false,
            RequestedConnectionTimeout = TimeSpan.FromSeconds(10)
        };
    }

    public static void Declare(IModel channel) =>
        channel.QueueDeclare(Name, durable: true, exclusive: false, autoDelete: false);
}

public sealed class AppointmentEmailPublisher(
    IServiceScopeFactory scopes,
    IConfiguration configuration,
    ILogger<AppointmentEmailPublisher> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                using var scope = scopes.CreateScope();
                var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
                var pending = await db.AppointmentEmailOutbox
                    .Where(x => x.PublishedAt == null && x.SentAt == null)
                    .OrderBy(x => x.CreatedAt)
                    .Take(50)
                    .ToListAsync(stoppingToken);
                if (pending.Count > 0)
                {
                    using var connection = AppointmentEmailQueue.CreateFactory(configuration).CreateConnection();
                    using var channel = connection.CreateModel();
                    AppointmentEmailQueue.Declare(channel);
                    channel.ConfirmSelect();
                    var returned = false;
                    channel.BasicReturn += (_, _) => returned = true;
                    foreach (var item in pending)
                    {
                        returned = false;
                        var properties = channel.CreateBasicProperties();
                        properties.Persistent = true;
                        properties.MessageId = item.Id.ToString();
                        channel.BasicPublish("", AppointmentEmailQueue.Name, true, properties,
                            Encoding.UTF8.GetBytes(item.Id.ToString()));
                        channel.WaitForConfirmsOrDie(TimeSpan.FromSeconds(10));
                        if (returned)
                            throw new InvalidOperationException("RabbitMQ returned an unroutable appointment email message.");
                        item.PublishedAt = DateTime.UtcNow;
                        await db.SaveChangesAsync(stoppingToken);
                    }
                }
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
            catch (Exception exception)
            {
                logger.LogError(exception, "Publishing appointment emails failed; pending messages will be retried.");
            }

            await Task.Delay(TimeSpan.FromSeconds(10), stoppingToken);
        }
    }
}
