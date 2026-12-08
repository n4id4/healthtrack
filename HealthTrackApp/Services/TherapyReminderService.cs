using API.Services;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;

namespace API.Services;

// Svake minute provjerava terapije s uključenim podsjetnikom i u zadano vrijeme
// kreira notifikaciju (i šalje email ako je odabran).
public sealed class TherapyReminderService(
    IServiceScopeFactory scopeFactory,
    ILogger<TherapyReminderService> logger) : BackgroundService
{
    private static readonly TimeSpan DefaultTime = new(8, 0, 0);
    private static readonly TimeSpan CatchUpWindow = TimeSpan.FromHours(2);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromMinutes(1));
        do
        {
            try
            {
                await SendDueRemindersAsync(stoppingToken);
            }
            catch (Exception exception) when (exception is not OperationCanceledException)
            {
                logger.LogError(exception, "Therapy reminder check failed.");
            }
        }
        while (await timer.WaitForNextTickAsync(stoppingToken));
    }

    private async Task SendDueRemindersAsync(CancellationToken cancellationToken)
    {
        using var scope = scopeFactory.CreateScope();
        var dbContext = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
        var emailSender = scope.ServiceProvider.GetRequiredService<IEmailSender>();

        var now = DateTime.Now;
        var today = now.Date;

        var therapies = await dbContext.Therapies
            .Include(t => t.Medication)
            .Include(t => t.Patient)
            .Where(t => t.ReminderEnabled && t.IsActive &&
                (t.ReminderLastSentDate == null || t.ReminderLastSentDate < today) &&
                (t.EndDate == null || t.EndDate >= today))
            .ToListAsync(cancellationToken);

        foreach (var therapy in therapies)
        {
            if (therapy.StartDate.ToLocalTime().Date > today)
            {
                continue;
            }

            var reminderTime = TimeSpan.TryParse(therapy.ReminderTime, out var parsed)
                ? parsed
                : DefaultTime;

            if (now.TimeOfDay < reminderTime || now.TimeOfDay >= reminderTime + CatchUpWindow)
            {
                continue;
            }

            var medicationName = !string.IsNullOrWhiteSpace(therapy.Medication?.Name)
                ? therapy.Medication!.Name
                : therapy.Dosage;
            var title = string.IsNullOrWhiteSpace(therapy.ReminderTitle)
                ? "Vrijeme je za lijek"
                : therapy.ReminderTitle.Trim();
            var message = string.IsNullOrWhiteSpace(therapy.ReminderMessage)
                ? $"Podsjetnik: uzmite {medicationName}."
                : therapy.ReminderMessage.Trim();

            if (therapy.Patient?.InAppNotificationsEnabled == true)
            {
                dbContext.Notifications.Add(new Notification
                {
                    UserId = therapy.PatientId,
                    Title = title,
                    Message = message,
                    Type = "Reminder",
                    SendEmail = therapy.ReminderEmailEnabled,
                    IsRead = false,
                    CreatedAt = DateTime.UtcNow,
                });
            }
            therapy.ReminderLastSentDate = today;
            await dbContext.SaveChangesAsync(cancellationToken);

            var email = therapy.Patient?.Email;
            if (!therapy.ReminderEmailEnabled || string.IsNullOrWhiteSpace(email))
            {
                continue;
            }

            try
            {
                await emailSender.SendEmailAsync(
                    email,
                    title,
                    $"{message}\n\nHealthTrack",
                    $"<p>{System.Net.WebUtility.HtmlEncode(message)}</p><p>HealthTrack</p>",
                    cancellationToken);
            }
            catch (Exception exception) when (exception is not OperationCanceledException)
            {
                logger.LogWarning(exception, "Reminder email for therapy {TherapyId} failed.", therapy.Id);
            }
        }
    }
}
