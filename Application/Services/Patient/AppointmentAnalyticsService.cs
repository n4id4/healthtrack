using Application.DTOs;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;

namespace Application.Services.Patient;

public sealed class AppointmentAnalyticsService(ApplicationDbContext db) : IAppointmentAnalyticsService
{
    public async Task<AppointmentAnalyticsResponse?> GetAsync(
        string doctorId, DateTimeOffset from, DateTimeOffset to, CancellationToken cancellationToken)
    {
        var doctor = await db.Doctors.AsNoTracking()
            .Where(d => d.Id == doctorId)
            .Select(d => new { d.Department })
            .SingleOrDefaultAsync(cancellationToken);
        if (doctor is null) return null;

        var fromUtc = from.UtcDateTime;
        var toUtc = to.UtcDateTime;
        var appointments = await db.Appointments.AsNoTracking()
            .Where(a => a.DoctorId == doctorId && a.AppointmentDate >= fromUtc && a.AppointmentDate < toUtc)
            .OrderBy(a => a.AppointmentDate)
            .Select(a => new { a.AppointmentDate, a.Status })
            .ToListAsync(cancellationToken);
        return new AppointmentAnalyticsResponse(doctor.Department,
            appointments.Select(a => new AppointmentAnalyticsItem(
                new DateTimeOffset(DateTime.SpecifyKind(a.AppointmentDate, DateTimeKind.Utc)), a.Status)).ToList());
    }
}
