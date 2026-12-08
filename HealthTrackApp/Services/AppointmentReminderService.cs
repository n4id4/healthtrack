using Application.DTOs;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;

namespace API.Services;

public enum AppointmentReminderStatus { Sent, Queued, NotificationOnly, NoEmailAddress, NotFound, EmailFailed }

public class AppointmentReminderService(
    ApplicationDbContext db,
    IEmailSender emailSender,
    ILogger<AppointmentReminderService> logger,
    IConfiguration configuration)
{
    public async Task<AppointmentReminderStatus> SendAsync(
        string doctorId,
        int appointmentId,
        AppointmentReminderRequest request,
        CancellationToken cancellationToken)
    {
        var appointment = await db.Appointments
            .AsNoTracking()
            .Include(a => a.Patient)
            .FirstOrDefaultAsync(a => a.Id == appointmentId && a.DoctorId == doctorId, cancellationToken);

        if (appointment == null)
            return AppointmentReminderStatus.NotFound;

        const string title = "Podsjetnik na termin";
        var when = appointment.AppointmentDate.ToString("dd.MM.yyyy. HH:mm");
        var message = $"Podsjećamo Vas na termin ({appointment.AppointmentType}) dana {when}" +
                      (string.IsNullOrWhiteSpace(appointment.Location) ? "." : $", lokacija: {appointment.Location}.");
        var extra = request.Message?.Trim();
        if (!string.IsNullOrEmpty(extra))
            message += $"\n\nPoruka doktora: {extra}";

        var patientEmail = appointment.Patient?.Email;
        var sendEmail = request.SendEmail && !string.IsNullOrWhiteSpace(patientEmail);

        db.Notifications.Add(new Notification
        {
            UserId = appointment.PatientId,
            Title = title,
            Message = message,
            Type = "Reminder",
            SendEmail = sendEmail,
            CreatedAt = DateTime.UtcNow
        });
        var encoded = System.Net.WebUtility.HtmlEncode(message).Replace("\n", "<br/>");
        if (sendEmail && configuration.GetValue<bool>("AppointmentEmailQueue:Enabled"))
        {
            db.AppointmentEmailOutbox.Add(new AppointmentEmailOutbox
            {
                Id = Guid.NewGuid(),
                Recipient = patientEmail!,
                Subject = title,
                TextBody = $"{message}\n\nHealthTrack",
                HtmlBody = $"<p>{encoded}</p><p>HealthTrack</p>",
                CreatedAt = DateTime.UtcNow
            });
        }
        await db.SaveChangesAsync(cancellationToken);

        if (!sendEmail)
            return request.SendEmail ? AppointmentReminderStatus.NoEmailAddress : AppointmentReminderStatus.NotificationOnly;
        if (configuration.GetValue<bool>("AppointmentEmailQueue:Enabled"))
            return AppointmentReminderStatus.Queued;

        try
        {
            await emailSender.SendEmailAsync(
                patientEmail!,
                title,
                $"{message}\n\nHealthTrack",
                $"<p>{encoded}</p><p>HealthTrack</p>",
                cancellationToken);
            return AppointmentReminderStatus.Sent;
        }
        catch (Exception exception) when (exception is not OperationCanceledException)
        {
            logger.LogWarning(exception, "Appointment reminder email for {AppointmentId} failed.", appointmentId);
            return AppointmentReminderStatus.EmailFailed;
        }
    }
}