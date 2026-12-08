using System.Text;
using API.Services;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

public sealed class EmailWorker(
    IServiceScopeFactory scopes,
    IConfiguration configuration,
    ILogger<EmailWorker> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                using var connection = AppointmentEmailQueue.CreateFactory(configuration).CreateConnection();
                using var channel = connection.CreateModel();
                AppointmentEmailQueue.Declare(channel);
                channel.ConfirmSelect();
                var returned = false;
                channel.BasicReturn += (_, _) => returned = true;
                logger.LogInformation("Appointment email worker connected to RabbitMQ.");
                while (!stoppingToken.IsCancellationRequested && connection.IsOpen)
                {
                    var delivery = channel.BasicGet(AppointmentEmailQueue.Name, autoAck: false);
                    if (delivery == null)
                    {
                        await Task.Delay(TimeSpan.FromSeconds(2), stoppingToken);
                        continue;
                    }

                    try
                    {
                        if (!Guid.TryParse(Encoding.UTF8.GetString(delivery.Body.Span), out var id))
                        {
                            logger.LogError("Discarding invalid appointment email message.");
                            channel.BasicReject(delivery.DeliveryTag, requeue: false);
                            continue;
                        }
                        using var scope = scopes.CreateScope();
                        var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
                        await using var transaction = await db.Database.BeginTransactionAsync(stoppingToken);
                        var item = await db.AppointmentEmailOutbox
                            .FromSqlInterpolated($"SELECT * FROM AppointmentEmailOutbox WITH (UPDLOCK, ROWLOCK) WHERE Id = {id}")
                            .SingleOrDefaultAsync(stoppingToken);
                        if (item == null)
                            throw new InvalidOperationException($"Appointment email {id} was not found in the outbox.");
                        var sent = false;
                        if (item.SentAt == null)
                        {
                            var sender = scope.ServiceProvider.GetRequiredService<IEmailSender>();
                            await sender.SendEmailAsync(item.Recipient, item.Subject, item.TextBody, item.HtmlBody, stoppingToken);
                            item.SentAt = DateTime.UtcNow;
                            await db.SaveChangesAsync(stoppingToken);
                            sent = true;
                        }
                        await transaction.CommitAsync(stoppingToken);
                        if (sent)
                            logger.LogInformation("Appointment email {Id} accepted by email provider.", id);
                        channel.BasicAck(delivery.DeliveryTag, multiple: false);
                    }
                    catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
                    {
                        throw;
                    }
                    catch (Exception exception)
                    {
                        logger.LogError(exception, "Appointment email delivery failed; retrying after 30 seconds.");
                        await Task.Delay(TimeSpan.FromSeconds(30), stoppingToken);
                        var properties = channel.CreateBasicProperties();
                        properties.Persistent = true;
                        properties.MessageId = delivery.BasicProperties.MessageId;
                        returned = false;
                        channel.BasicPublish("", AppointmentEmailQueue.Name, true, properties, delivery.Body);
                        channel.WaitForConfirmsOrDie(TimeSpan.FromSeconds(10));
                        if (returned)
                            throw new InvalidOperationException("RabbitMQ returned an unroutable retry message.");
                        channel.BasicAck(delivery.DeliveryTag, multiple: false);
                    }
                }
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
            catch (Exception exception)
            {
                logger.LogError(exception, "Email worker connection failed; retrying after 10 seconds.");
                await Task.Delay(TimeSpan.FromSeconds(10), stoppingToken);
            }
        }
    }
}
