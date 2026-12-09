using Application.DTOs;
using Application.DTOs.Models;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Application.Services.Patient
{
    public class AppointmentService : IAppointmentService
    {
        private readonly ApplicationDbContext dbContext;
        private readonly UserManager<User> _userManager;

        public AppointmentService(ApplicationDbContext dbContext, UserManager<User> userManager)
        {
            this.dbContext = dbContext;
            _userManager = userManager;
        }

        public PagedResult<AppointmentModel> GetAppointments(string patientId, int page = 0, int pageSize = 100)
        {
            var appointments = dbContext.Appointments
                .Where(a => a.PatientId == patientId)
                .OrderByDescending(a => a.AppointmentDate)
                .ThenByDescending(a => a.Id)
                .Select(a => new AppointmentModel
                {
                    Id = a.Id,
                    AppointmentDate = a.AppointmentDate,
                    AppointmentType = a.AppointmentType,
                    Status = a.Status,
                    Location = a.Location,
                    Notes = a.Notes,
                    DoctorName = a.Doctor != null
                        ? string.Concat(a.Doctor.FirstName, " ", a.Doctor.LastName)
                        : null,
                })
                .ToPage(page, pageSize);

            // AppointmentDate se u bazi čuva kao UTC, ali EF Core ga učitava kao
            // DateTimeKind.Unspecified, pa JSON serijalizacija ne dodaje "Z" oznaku.
            // Bez nje Flutter klijent tumači vrijeme kao lokalno umjesto UTC, što
            // uzrokuje pomak za razliku vremenske zone (npr. 15:30 prikazano kao 13:30).
            foreach (var appointment in appointments.ResultList)
            {
                appointment.AppointmentDate = DateTime.SpecifyKind(appointment.AppointmentDate, DateTimeKind.Utc);
            }

            return appointments;
        }

        public PagedResult<AppointmentModel> GetDoctorAppointments(string doctorId, DateTime from, DateTime to, int page = 0, int pageSize = 100)
        {
            var fromUtc = DateTime.SpecifyKind(from, DateTimeKind.Utc);
            var toUtc = DateTime.SpecifyKind(to, DateTimeKind.Utc);

            var appointments = dbContext.Appointments
                .Where(a => a.DoctorId == doctorId &&
                            a.AppointmentDate >= fromUtc &&
                            a.AppointmentDate < toUtc &&
                            a.Status != "Cancelled" &&
                            a.Status != "Otkazan")
                .OrderBy(a => a.AppointmentDate)
                .ThenBy(a => a.Id)
                .Select(a => new AppointmentModel
                {
                    Id = a.Id,
                    AppointmentDate = a.AppointmentDate,
                    AppointmentType = a.AppointmentType,
                    Status = a.Status,
                    Location = a.Location,
                    Notes = a.Notes,
                    PatientName = a.Patient != null
                        ? string.Concat(a.Patient.FirstName, " ", a.Patient.LastName)
                        : null,
                })
                .ToPage(page, pageSize);

            // AppointmentDate se u bazi čuva kao UTC (vidi napomenu u GetAppointments).
            foreach (var appointment in appointments.ResultList)
            {
                appointment.AppointmentDate = DateTime.SpecifyKind(appointment.AppointmentDate, DateTimeKind.Utc);
            }

            return appointments;
        }

        public void CancelDoctorAppointment(string doctorId, int appointmentId)
        {
            var appointment = dbContext.Appointments
                .Include(a => a.Doctor)
                .Include(a => a.Patient)
                .FirstOrDefault(a => a.Id == appointmentId && a.DoctorId == doctorId);

            if (appointment == null)
                throw new Exception("Termin nije pronađen.");

            if (appointment.Status == "Cancelled" || appointment.Status == "Otkazan")
                return;

            appointment.Status = "Otkazan";
            appointment.UpdatedAt = DateTime.UtcNow;

            var doctorName = appointment.Doctor != null
                ? $"{appointment.Doctor.FirstName} {appointment.Doctor.LastName}".Trim()
                : "Doktor";

            if (appointment.Patient?.InAppNotificationsEnabled == true)
            {
                dbContext.Notifications.Add(new Domain.Entities.Notification
                {
                    UserId = appointment.PatientId,
                    Title = "Doktor je otkazao termin",
                    Message = $"{doctorName} • {appointment.AppointmentDate:dd.MM.yyyy. HH:mm} UTC",
                    Type = "Reminder",
                    SendEmail = false,
                    IsRead = false,
                    CreatedAt = DateTime.UtcNow,
                });
            }

            dbContext.SaveChanges();
        }

        public void CancelMyAppointment(string patientId, int appointmentId)
        {
            var appointment = dbContext.Appointments
                .Include(a => a.Patient)
                .FirstOrDefault(a => a.Id == appointmentId && a.PatientId == patientId);

            if (appointment == null)
                throw new Exception("Termin nije pronađen.");

            if (appointment.Status == "Cancelled" || appointment.Status == "Otkazan")
                return;

            appointment.Status = "Otkazan";
            appointment.UpdatedAt = DateTime.UtcNow;

            if (!string.IsNullOrWhiteSpace(appointment.DoctorId))
            {
                var patientName = appointment.Patient != null
                    ? $"{appointment.Patient.FirstName} {appointment.Patient.LastName}".Trim()
                    : "Pacijent";

                dbContext.Notifications.Add(new Domain.Entities.Notification
                {
                    UserId = appointment.DoctorId,
                    Title = "Pacijent je otkazao termin",
                    Message = $"{patientName} • {appointment.AppointmentDate.ToLocalTime():dd.MM. HH:mm}",
                    Type = "Reminder",
                    SendEmail = false,
                    IsRead = false,
                    CreatedAt = DateTime.UtcNow,
                });
            }

            dbContext.SaveChanges();
        }

        public void BookAppointment(string userId, string role, AppointmentBookRequest request)
        {
            var isDoctor = string.Equals(role, "Doctor", StringComparison.OrdinalIgnoreCase);
            var otherPartyId = isDoctor ? request.PatientId : request.DoctorId;

            if (string.IsNullOrWhiteSpace(otherPartyId))
                throw new ArgumentException(isDoctor ? "PatientId je obavezan" : "DoctorId je obavezan");

            var insert = new AppointmentInsertRequest
            {
                AppointmentDate = request.AppointmentDate,
                AppointmentType = request.AppointmentType,
                Location = request.Location,
                Notes = request.Notes,
            };

            if (isDoctor)
                AddAppointment(otherPartyId, userId, insert);
            else
                AddAppointment(userId, otherPartyId, insert);
        }

        public void AddAppointment(string patientId, string doctorId, AppointmentInsertRequest request)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == patientId);

            if (patient == null)
                throw new Exception($"Patient with id {patientId} not found");

            var doctor = _userManager.Users.OfType<Domain.Entities.Doctor>()
                .FirstOrDefault(d => d.Id == doctorId);

            if (doctor == null)
                throw new Exception("Doctor not found");

            if (request.AppointmentDate <= DateTime.UtcNow)
                throw new Exception("Termin mora biti u budućnosti");

            var doctorIsBusy = dbContext.Appointments.Any(a =>
                a.DoctorId == doctorId &&
                a.AppointmentDate == request.AppointmentDate &&
                a.Status != "Cancelled" &&
                a.Status != "Otkazan");

            if (doctorIsBusy)
                throw new Exception("Doktor je zauzet u odabranom terminu");

            var appointment = new Appointment
            {
                PatientId = patientId,
                DoctorId = doctorId,
                AppointmentDate = request.AppointmentDate,
                AppointmentType = string.IsNullOrWhiteSpace(request.AppointmentType)
                    ? "Kontrola"
                    : request.AppointmentType.Trim(),
                Status = "Zakazano",
                Location = request.Location,
                Notes = request.Notes,
                CreatedAt = DateTime.UtcNow,
            };

            dbContext.Appointments.Add(appointment);
            dbContext.SaveChanges();
        }

        public List<DateTime> GetAvailableAppointmentSlots(string patientId, string doctorId, DateTime date)
        {
            return GetAvailableAppointmentSlotsForDoctor(doctorId, date);
        }

        public PagedResult<DoctorLookupModel> GetDoctorsForAppointments(int page = 0, int pageSize = 100)
        {
            return _userManager.Users
                .OfType<Domain.Entities.Doctor>()
                .Where(d => d.IsActive)
                .OrderBy(d => d.FirstName)
                .ThenBy(d => d.LastName)
                .ThenBy(d => d.Id)
                .Select(d => new DoctorLookupModel
                {
                    DoctorId = d.Id,
                    FullName = string.Concat(d.FirstName, " ", d.LastName),
                    Specialization = d.Specialization,
                })
                .ToPage(page, pageSize);
        }

        public List<DateTime> GetAvailableAppointmentSlotsForDoctor(string doctorId, DateTime date)
        {
            var dayStart = date.ToUniversalTime().Date;
            var dayEnd = dayStart.AddDays(1);

            var busySlots = dbContext.Appointments
                .Where(a => a.DoctorId == doctorId &&
                            a.AppointmentDate >= dayStart &&
                            a.AppointmentDate < dayEnd &&
                            a.Status != "Cancelled" &&
                            a.Status != "Otkazan")
                .Select(a => a.AppointmentDate)
                .ToList();

            var available = new List<DateTime>();
            const int startHour = 8;
            const int endHour = 16;

            for (var hour = startHour; hour < endHour; hour++)
            {
                var slotOnHour = dayStart.AddHours(hour);
                var slotOnHalfHour = dayStart.AddHours(hour).AddMinutes(30);

                if (slotOnHour > DateTime.UtcNow && !busySlots.Contains(slotOnHour))
                    available.Add(slotOnHour);

                if (slotOnHalfHour > DateTime.UtcNow && !busySlots.Contains(slotOnHalfHour))
                    available.Add(slotOnHalfHour);
            }

            return available.OrderBy(s => s).ToList();
        }

    }
}
