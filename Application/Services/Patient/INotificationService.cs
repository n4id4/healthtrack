using Application.DTOs;
using Application.DTOs.Models;

namespace Application.Services.Patient
{
    public interface INotificationService
    {
        Task<bool?> GetPatientPreferenceAsync(string patientId, CancellationToken cancellationToken);
        Task<bool?> SetPatientPreferenceAsync(string patientId, bool enabled, CancellationToken cancellationToken);
        PagedResult<NotificationModel> GetDoctorNotifications(string doctorId, int page = 0, int pageSize = 10);
        void MarkDoctorNotificationAsRead(string doctorId, int notificationId);
        PagedResult<NotificationModel> GetPatientNotifications(string patientId, int page = 0, int pageSize = 50);
        void MarkPatientNotificationAsRead(string patientId, int notificationId);
        void DeletePatientNotification(string patientId, int notificationId);
    }
}
