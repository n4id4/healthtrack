using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface INotificationService
    {
        Task<bool?> GetPatientPreferenceAsync(string patientId, CancellationToken cancellationToken);
        Task<bool?> SetPatientPreferenceAsync(string patientId, bool enabled, CancellationToken cancellationToken);
        List<NotificationModel> GetDoctorNotifications(string doctorId, int take = 10);
        void MarkDoctorNotificationAsRead(string doctorId, int notificationId);
        List<NotificationModel> GetPatientNotifications(string patientId, int take = 50);
        void MarkPatientNotificationAsRead(string patientId, int notificationId);
        void DeletePatientNotification(string patientId, int notificationId);
    }
}
