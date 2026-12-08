using Application.DTOs;

namespace Application.Services.Patient;

public interface IAppointmentAnalyticsService
{
    Task<AppointmentAnalyticsResponse?> GetAsync(
        string doctorId, DateTimeOffset from, DateTimeOffset to, CancellationToken cancellationToken);
}
