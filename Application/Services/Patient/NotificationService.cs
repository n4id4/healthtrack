using Application.DTOs;
using Application.DTOs.Models;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Application.Services.Patient
{
    public class NotificationService : INotificationService
    {
        private readonly ApplicationDbContext dbContext;

        public NotificationService(ApplicationDbContext dbContext)
        {
            this.dbContext = dbContext;
        }

        public async Task<bool?> GetPatientPreferenceAsync(string patientId, CancellationToken cancellationToken) =>
            await dbContext.Patients.Where(p => p.Id == patientId)
                .Select(p => (bool?)p.InAppNotificationsEnabled)
                .SingleOrDefaultAsync(cancellationToken);

        public async Task<bool?> SetPatientPreferenceAsync(string patientId, bool enabled, CancellationToken cancellationToken)
        {
            var patient = await dbContext.Patients.SingleOrDefaultAsync(p => p.Id == patientId, cancellationToken);
            if (patient == null) return null;
            patient.InAppNotificationsEnabled = enabled;
            await dbContext.SaveChangesAsync(cancellationToken);
            return enabled;
        }

        public PagedResult<NotificationModel> GetDoctorNotifications(string doctorId, int page = 0, int pageSize = 10)
        {
            var now = DateTime.UtcNow;
            var upcomingAppointments = dbContext.Appointments
                .Include(a => a.Patient)
                .Where(a => a.DoctorId == doctorId &&
                    a.AppointmentDate >= now &&
                    a.Status != "Cancelled" &&
                    a.Status != "Otkazan")
                .OrderBy(a => a.AppointmentDate)
                .Take(20)
                .ToList();

            var reminderNotifications = dbContext.Notifications
                .Where(n => n.UserId == doctorId && n.Type == "Reminder")
                .OrderByDescending(n => n.CreatedAt)
                .Take(50)
                .ToList();

            foreach (var appointment in upcomingAppointments)
            {
                var patientName = appointment.Patient != null
                    ? $"{appointment.Patient.FirstName} {appointment.Patient.LastName}".Trim()
                    : "Pacijent";

                var message = $"{patientName} • {appointment.AppointmentDate:dd.MM. HH:mm}";
                var alreadyExists = reminderNotifications.Any(n =>
                    n.UserId == doctorId &&
                    n.Title == "Podsetnik da imate termin" &&
                    n.Message == message) ||
                    dbContext.Notifications.Any(n => n.UserId == doctorId && n.Type == "Reminder" &&
                       n.Title == "Podsetnik da imate termin" && n.Message == message);

                if (!alreadyExists)
                {
                    var notification = new Domain.Entities.Notification
                    {
                        UserId = doctorId,
                        Title = "Podsetnik da imate termin",
                        Message = message,
                        Type = "Reminder",
                        SendEmail = true,
                        IsRead = false,
                        CreatedAt = DateTime.UtcNow,
                    };

                    dbContext.Notifications.Add(notification);
                    reminderNotifications.Insert(0, notification);
                }
            }

            dbContext.SaveChanges();

            return dbContext.Notifications
                .Where(n => n.UserId == doctorId && n.Type == "Reminder")
                .OrderByDescending(n => n.CreatedAt)
                .ThenByDescending(n => n.Id)
                .Select(n => new NotificationModel
                {
                    Id = n.Id,
                    UserId = n.UserId,
                    Title = n.Title,
                    Message = n.Message,
                    Type = n.Type,
                    IsRead = n.IsRead,
                    SendEmail = n.SendEmail,
                    CreatedAt = n.CreatedAt,
                    ReadAt = n.ReadAt,
                })
                .ToPage(page, pageSize);
        }

        public PagedResult<NotificationModel> GetPatientNotifications(string patientId, int page = 0, int pageSize = 50)
        {
            var now = DateTime.UtcNow;
            var enabled = dbContext.Patients
                .Any(p => p.Id == patientId && p.InAppNotificationsEnabled);
            var upcomingAppointments = dbContext.Appointments
                .Include(a => a.Doctor)
                .Where(a => enabled && a.PatientId == patientId &&
                    a.AppointmentDate >= now &&
                    a.Status != "Cancelled" &&
                    a.Status != "Otkazan")
                .OrderBy(a => a.AppointmentDate)
                .Take(20)
                .ToList();

            var notifications = dbContext.Notifications
                .Where(n => n.UserId == patientId && (n.Type == "Reminder" || n.Type == "Dismissed"))
                .OrderByDescending(n => n.CreatedAt)
                .Take(100)
                .ToList();

            foreach (var appointment in upcomingAppointments)
            {
                var doctorName = appointment.Doctor != null
                    ? $"{appointment.Doctor.FirstName} {appointment.Doctor.LastName}".Trim()
                    : "Doktor";
                var title = "Podsjetnik da imate zakazan pregled";
                var message = $"{doctorName} • {appointment.AppointmentDate:dd.MM. HH:mm}";

                if (!notifications.Any(n => n.Title == title && n.Message == message) &&
                    !dbContext.Notifications.Any(n => n.UserId == patientId &&
                        (n.Type == "Reminder" || n.Type == "Dismissed") &&
                        n.Title == title && n.Message == message))
                {
                    var notification = new Domain.Entities.Notification
                    {
                        UserId = patientId,
                        Title = title,
                        Message = message,
                        Type = "Reminder",
                        IsRead = false,
                        CreatedAt = now,
                    };
                    dbContext.Notifications.Add(notification);
                    notifications.Add(notification);
                }
            }

            dbContext.SaveChanges();

            return dbContext.Notifications
                .Where(n => n.UserId == patientId && n.Type == "Reminder")
                .OrderByDescending(n => n.CreatedAt)
                .ThenByDescending(n => n.Id)
                .Select(n => new NotificationModel
                {
                    Id = n.Id,
                    UserId = n.UserId,
                    Title = n.Title,
                    Message = n.Message,
                    Type = n.Type,
                    IsRead = n.IsRead,
                    SendEmail = n.SendEmail,
                    CreatedAt = n.CreatedAt,
                    ReadAt = n.ReadAt,
                })
                .ToPage(page, pageSize);
        }

        public void MarkPatientNotificationAsRead(string patientId, int notificationId)
        {
            var notification = dbContext.Notifications
                .FirstOrDefault(n => n.Id == notificationId && n.UserId == patientId);

            if (notification == null)
                throw new Exception("Notification not found.");

            notification.IsRead = true;
            notification.ReadAt = DateTime.UtcNow;
            dbContext.SaveChanges();
        }
        public void DeletePatientNotification(string patientId, int notificationId)
        {
            var notification = dbContext.Notifications
                .FirstOrDefault(n => n.Id == notificationId && n.UserId == patientId);

            if (notification == null)
                throw new Exception("Notification not found.");

            notification.Type = "Dismissed";
            notification.IsRead = true;
            notification.ReadAt = DateTime.UtcNow;
            dbContext.SaveChanges();
        }
        public void MarkDoctorNotificationAsRead(string doctorId, int notificationId)
        {
            var notification = dbContext.Notifications
                .FirstOrDefault(n => n.Id == notificationId && n.UserId == doctorId);

            if (notification == null)
                throw new Exception("Notification not found.");

            notification.IsRead = true;
            notification.ReadAt = DateTime.UtcNow;
            dbContext.SaveChanges();
        }

    }
}
