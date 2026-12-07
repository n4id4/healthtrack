using Application.DTOs;
using Application.DTOs.Models;
using Application.SearchObjects;
using Application.Services.Base;
using AutoMapper;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.Identity;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;

namespace Application.Services.Patient
{
    public class PatientService : BaseCRUDService<PatientModel, PatientSearchObject, PatientInsertRequest, PatientUpdateRequest, Domain.Entities.Patient, string>,
        IPatientService
    {
        private readonly UserManager<User> _userManager;

        public PatientService(ApplicationDbContext dbContext, IMapper mapper, UserManager<User> userManager) 
            : base(dbContext, mapper)
        {
            _userManager = userManager;
        }

        public override PatientModel Insert(PatientInsertRequest request)
        {
            var patient = Mapper.Map<Domain.Entities.Patient>(request);
            
            // Koristimo UserManager za kreiranje pacijenta
            var result = _userManager.CreateAsync(patient).GetAwaiter().GetResult();
            
            if (!result.Succeeded)
            {
                var errors = string.Join(", ", result.Errors.Select(e => e.Description));
                throw new Exception($"Failed to create patient: {errors}");
            }

            return Mapper.Map<PatientModel>(patient);
        }

        public override PatientModel Update(string id, PatientUpdateRequest request)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == id.ToString());
            
            if (patient == null)
            {
                throw new Exception($"Patient with id {id} not found");
            }

            // Mapiramo promjene na postojeći entitet
            Mapper.Map(request, patient);
            patient.UpdatedAt = DateTime.UtcNow;

            var result = _userManager.UpdateAsync(patient).GetAwaiter().GetResult();
            
            if (!result.Succeeded)
            {
                var errors = string.Join(", ", result.Errors.Select(e => e.Description));
                throw new Exception($"Failed to update patient: {errors}");
            }

            return Mapper.Map<PatientModel>(patient);
        }

        public PatientModel? GetPatientProfile(string patientId)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == patientId);

            return patient == null ? null : Mapper.Map<PatientModel>(patient);
        }

        public DoctorProfileModel? GetDoctorProfile(string doctorId)
        {
            var doctor = _userManager.Users.OfType<Domain.Entities.Doctor>()
                .FirstOrDefault(d => d.Id == doctorId);

            return doctor == null ? null : MapDoctorProfile(doctor);
        }

        public DoctorProfileModel UpdateDoctorProfile(
            string doctorId,
            DoctorProfileUpdateRequest request)
        {
            var doctor = _userManager.Users.OfType<Domain.Entities.Doctor>()
                .FirstOrDefault(d => d.Id == doctorId);
            if (doctor == null)
            {
                throw new KeyNotFoundException($"Doctor with id {doctorId} not found");
            }

            doctor.FirstName = request.FirstName.Trim();
            doctor.LastName = request.LastName.Trim();
            doctor.DateOfBirth = request.DateOfBirth;
            doctor.Address = request.Address?.Trim();
            doctor.PhoneNumber = request.PhoneNumber?.Trim();
            doctor.Specialization = request.Specialization.Trim();
            doctor.Department = request.Department.Trim();
            doctor.UpdatedAt = DateTime.UtcNow;

            var result = _userManager.UpdateAsync(doctor).GetAwaiter().GetResult();
            if (!result.Succeeded)
            {
                var errors = string.Join(", ", result.Errors.Select(e => e.Description));
                throw new Exception($"Failed to update doctor profile: {errors}");
            }

            return MapDoctorProfile(doctor);
        }

        private static DoctorProfileModel MapDoctorProfile(Domain.Entities.Doctor doctor)
        {
            return new DoctorProfileModel
            {
                DoctorId = doctor.Id,
                FirstName = doctor.FirstName,
                LastName = doctor.LastName,
                DateOfBirth = doctor.DateOfBirth,
                Address = doctor.Address,
                PhoneNumber = doctor.PhoneNumber,
                Email = doctor.Email ?? string.Empty,
                Specialization = doctor.Specialization,
                Department = doctor.Department
            };
        }

        public void AddDiagnosis(string patientId, DiagnosisInsertRequest request)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == patientId);

            if (patient == null)
            {
                throw new Exception($"Patient with id {patientId} not found");
            }

            var diagnosis = new Diagnosis
            {
                PatientId = patientId,
                DiagnosisName = request.DiagnosisName,
                Description = request.Description,
                DiagnosedDate = request.DiagnosedDate ?? DateTime.UtcNow,
                PrescribedBy = request.PrescribedBy,
                IsActive = request.IsActive,
                CreatedAt = DateTime.UtcNow,
            };

            dbContext.Diagnoses.Add(diagnosis);
            dbContext.SaveChanges();
        }

        public void SetDiagnosisActive(string patientId, int diagnosisId, bool isActive)
        {
            var diagnosis = dbContext.Diagnoses
                .FirstOrDefault(d => d.Id == diagnosisId && d.PatientId == patientId);

            if (diagnosis == null)
            {
                throw new Exception("Diagnosis not found.");
            }

            diagnosis.IsActive = isActive;
            diagnosis.ResolvedDate = isActive ? null : DateTime.UtcNow;
            dbContext.SaveChanges();
        }

        public List<DiagnosisModel> GetDiagnoses(string patientId)
        {
            return dbContext.Diagnoses
                .Where(d => d.PatientId == patientId)
                .OrderByDescending(d => d.DiagnosedDate)
                .Select(d => new DiagnosisModel
                {
                    Id = d.Id,
                    DiagnosisName = d.DiagnosisName,
                    Description = d.Description,
                    DiagnosedDate = d.DiagnosedDate,
                    IsActive = d.IsActive,
                })
                .ToList();
        }

        public void AddTherapy(string patientId, TherapyInsertRequest request)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == patientId);

            if (patient == null)
            {
                throw new Exception($"Patient with id {patientId} not found");
            }

            var normalizedTherapyName = request.TherapyName?.Trim();
            if (string.IsNullOrWhiteSpace(normalizedTherapyName))
            {
                throw new Exception("Therapy name is required");
            }

            var medication = dbContext.Medications
                .FirstOrDefault(m => m.Name == normalizedTherapyName);

            if (medication == null)
            {
                medication = new Medication
                {
                    Name = normalizedTherapyName,
                    Description = NormalizeOptional(request.MedicationInfo),
                    Dosage = NormalizeOptional(request.Dosage),
                    SideEffects = NormalizeOptional(request.SideEffects),
                    CreatedAt = DateTime.UtcNow,
                };

                dbContext.Medications.Add(medication);
                dbContext.SaveChanges();
            }
            else if (request.SideEffects != null)
            {
                medication.SideEffects = NormalizeOptional(request.SideEffects);
                dbContext.SaveChanges();
            }

            var therapy = new Therapy
            {
                PatientId = patientId,
                MedicationId = medication.Id,
                Dosage = NormalizeOptional(request.Dosage) ?? string.Empty,
                DiseaseType = request.DiseaseType,
                Frequency = string.IsNullOrWhiteSpace(request.Frequency)
                    ? "Po preporuci doktora"
                    : request.Frequency.Trim(),
                StartDate = request.StartDate ?? DateTime.UtcNow,
                EndDate = request.EndDate,
                IsActive = request.IsActive,
                Instructions = NormalizeOptional(request.Instructions),
                MedicationInfo = NormalizeOptional(request.MedicationInfo),
                ReminderTitle = NormalizeOptional(request.ReminderTitle),
                ReminderMessage = NormalizeOptional(request.ReminderMessage),
                ReminderTime = NormalizeReminderTime(request.ReminderTime),
                ReminderEmailEnabled = request.ReminderEmailEnabled,
                ReminderEnabled = !string.IsNullOrWhiteSpace(request.ReminderTime) || request.ReminderEmailEnabled,
                CreatedAt = DateTime.UtcNow,
            };

            dbContext.Therapies.Add(therapy);
            dbContext.SaveChanges();
        }

        public List<TherapyModel> GetTherapies(string patientId)
        {
            return dbContext.Therapies
                .Where(t => t.PatientId == patientId)
                .OrderByDescending(t => t.StartDate)
                .Select(t => new TherapyModel
                {
                    Id = t.Id,
                    TherapyName = t.Medication != null && !string.IsNullOrWhiteSpace(t.Medication.Name)
                        ? t.Medication.Name
                        : t.Dosage,
                    Dosage = t.Medication != null && t.Dosage == t.Medication.Name ? null : t.Dosage,
                    Instructions = !string.IsNullOrWhiteSpace(t.Instructions)
                        ? t.Instructions
                        : t.Medication!.Description,
                    MedicationInfo = t.MedicationInfo,
                    SideEffects = t.Medication != null ? t.Medication.SideEffects : null,
                    ReminderTitle = t.ReminderTitle,
                    ReminderMessage = t.ReminderMessage,
                    ReminderTime = t.ReminderTime,
                    ReminderEmailEnabled = t.ReminderEmailEnabled,
                    ReminderEnabled = t.ReminderEnabled,
                    Frequency = t.Frequency,
                    DiseaseType = t.DiseaseType,
                    StartDate = t.StartDate,
                    EndDate = t.EndDate,
                    IsActive = t.IsActive,
                })
                .ToList();
        }

        public List<PatientTherapyModel> GetMyTherapies(string patientId)
        {
            var dayStart = DateTime.UtcNow.Date;
            var dayEnd = dayStart.AddDays(1);

            return dbContext.Therapies
                .Where(t => t.PatientId == patientId && t.IsActive)
                .OrderByDescending(t => t.StartDate)
                .Select(t => new PatientTherapyModel
                {
                    Id = t.Id,
                    TherapyName = t.Medication != null && !string.IsNullOrWhiteSpace(t.Medication.Name)
                        ? t.Medication.Name
                        : t.Dosage,
                    Dosage = t.Medication != null && t.Dosage == t.Medication.Name ? null : t.Dosage,
                    Instructions = !string.IsNullOrWhiteSpace(t.Instructions)
                        ? t.Instructions
                        : t.Medication!.Description,
                    MedicationInfo = t.MedicationInfo,
                    SideEffects = t.Medication != null ? t.Medication.SideEffects : null,
                    ReminderTitle = t.ReminderTitle,
                    ReminderMessage = t.ReminderMessage,
                    ReminderTime = t.ReminderTime,
                    ReminderEmailEnabled = t.ReminderEmailEnabled,
                    ReminderEnabled = t.ReminderEnabled,
                    Frequency = t.Frequency,
                    DiseaseType = t.DiseaseType,
                    StartDate = t.StartDate,
                    EndDate = t.EndDate,
                    IsActive = t.IsActive,
                    TakenToday = t.TherapyLogs != null && t.TherapyLogs.Any(log =>
                        log.IsTaken &&
                        log.TakenAt >= dayStart &&
                        log.TakenAt < dayEnd),
                })
                .ToList();
        }

        public void MarkTherapyTaken(string patientId, int therapyId, TherapyTakenRequest request)
        {
            var therapy = dbContext.Therapies
                .FirstOrDefault(t => t.Id == therapyId && t.PatientId == patientId);

            if (therapy == null)
            {
                throw new Exception("Therapy not found.");
            }

            var now = DateTime.UtcNow;
            var dayStart = now.Date;
            var dayEnd = dayStart.AddDays(1);

            var existingLog = dbContext.TherapyLogs
                .Where(log => log.TherapyId == therapyId &&
                              log.TakenAt >= dayStart &&
                              log.TakenAt < dayEnd)
                .OrderByDescending(log => log.TakenAt)
                .FirstOrDefault();

            if (existingLog == null)
            {
                existingLog = new TherapyLog
                {
                    TherapyId = therapyId,
                    TakenAt = now,
                    IsTaken = request.IsTaken,
                    Notes = request.Notes,
                };

                dbContext.TherapyLogs.Add(existingLog);
            }
            else
            {
                existingLog.IsTaken = request.IsTaken;
                existingLog.Notes = request.Notes;
                existingLog.TakenAt = now;
            }

            dbContext.SaveChanges();
        }

        public TherapyModel UpdateTherapy(string patientId, int therapyId, TherapyUpdateRequest request)
        {
            var therapy = dbContext.Therapies
                .Include(t => t.Medication)
                .FirstOrDefault(t => t.Id == therapyId && t.PatientId == patientId);

            if (therapy == null)
            {
                throw new Exception("Therapy not found.");
            }

            var normalizedTherapyName = request.TherapyName?.Trim();
            if (string.IsNullOrWhiteSpace(normalizedTherapyName))
            {
                throw new Exception("Therapy name is required.");
            }

            var medication = dbContext.Medications
                .FirstOrDefault(m => m.Name == normalizedTherapyName);

            if (medication == null)
            {
                medication = new Medication
                {
                    Name = normalizedTherapyName,
                    Description = NormalizeOptional(request.MedicationInfo),
                    Dosage = NormalizeOptional(request.Dosage),
                    SideEffects = NormalizeOptional(request.SideEffects),
                    CreatedAt = DateTime.UtcNow,
                };

                dbContext.Medications.Add(medication);
                dbContext.SaveChanges();
            }
            else if (request.SideEffects != null)
            {
                medication.SideEffects = NormalizeOptional(request.SideEffects);
            }

            therapy.MedicationId = medication.Id;
            therapy.Dosage = NormalizeOptional(request.Dosage) ?? string.Empty;
            therapy.Instructions = NormalizeOptional(request.Instructions);
            therapy.MedicationInfo = NormalizeOptional(request.MedicationInfo);
            var hasReminderInput =
                !string.IsNullOrWhiteSpace(request.ReminderTitle) ||
                !string.IsNullOrWhiteSpace(request.ReminderMessage) ||
                !string.IsNullOrWhiteSpace(request.ReminderTime) ||
                request.ReminderEmailEnabled;
            if (hasReminderInput)
            {
                therapy.ReminderTitle = NormalizeOptional(request.ReminderTitle);
                therapy.ReminderMessage = NormalizeOptional(request.ReminderMessage);
                therapy.ReminderTime = NormalizeReminderTime(request.ReminderTime) ?? DefaultReminderTime;
                therapy.ReminderEmailEnabled = request.ReminderEmailEnabled;
                therapy.ReminderEnabled = true;
            }
            therapy.Frequency = string.IsNullOrWhiteSpace(request.Frequency)
                ? therapy.Frequency
                : request.Frequency.Trim();
            therapy.DiseaseType = request.DiseaseType;
            therapy.StartDate = request.StartDate ?? therapy.StartDate;
            therapy.EndDate = request.EndDate ?? therapy.EndDate;
            therapy.IsActive = request.IsActive;
            therapy.UpdatedAt = DateTime.UtcNow;

            dbContext.SaveChanges();

            return new TherapyModel
            {
                Id = therapy.Id,
                TherapyName = medication.Name,
                Dosage = therapy.Dosage == medication.Name ? null : therapy.Dosage,
                Instructions = !string.IsNullOrWhiteSpace(therapy.Instructions)
                    ? therapy.Instructions
                    : medication.Description,
                MedicationInfo = therapy.MedicationInfo,
                SideEffects = medication.SideEffects,
                ReminderTitle = therapy.ReminderTitle,
                ReminderMessage = therapy.ReminderMessage,
                ReminderTime = therapy.ReminderTime,
                ReminderEmailEnabled = therapy.ReminderEmailEnabled,
                ReminderEnabled = therapy.ReminderEnabled,
                Frequency = therapy.Frequency,
                DiseaseType = therapy.DiseaseType,
                StartDate = therapy.StartDate,
                EndDate = therapy.EndDate,
                IsActive = therapy.IsActive,
            };
        }

        private static readonly string[] JournalCategories =
            { "Supplements", "SelfImprovement", "Nutrition", "Gratitude" };

        public List<JournalEntryModel> GetJournalEntries(string userId, DateTime date, bool isDoctor = false)
        {
            var dayStart = date.Date;
            var dayEnd = dayStart.AddDays(1);

            var entriesForUser = dbContext.HealthJournals.Where(j => isDoctor
                ? j.DoctorId == userId
                : j.PatientId == userId);

            return entriesForUser
                .Where(j => j.EntryDate >= dayStart && j.EntryDate < dayEnd)
                .OrderBy(j => j.Id)
                .Select(j => new JournalEntryModel
                {
                    Id = j.Id,
                    Category = j.Category,
                    Content = j.Content,
                    EntryDate = j.EntryDate,
                })
                .ToList();
        }

        public JournalEntryModel AddJournalEntry(string userId, JournalEntryInsertRequest request, bool isDoctor = false)
        {
            var category = JournalCategories.FirstOrDefault(c =>
                string.Equals(c, request.Category?.Trim(), StringComparison.OrdinalIgnoreCase));
            if (category == null)
            {
                throw new Exception("Unknown journal category.");
            }

            var content = request.Content?.Trim();
            if (string.IsNullOrWhiteSpace(content))
            {
                throw new Exception("Journal entry content is required.");
            }

            var entry = new HealthJournal
            {
                PatientId = isDoctor ? null : userId,
                DoctorId = isDoctor ? userId : null,
                Category = category,
                Content = content,
                EntryDate = request.EntryDate ?? DateTime.Now,
            };

            dbContext.HealthJournals.Add(entry);
            dbContext.SaveChanges();

            return new JournalEntryModel
            {
                Id = entry.Id,
                Category = entry.Category,
                Content = entry.Content,
                EntryDate = entry.EntryDate,
            };
        }

        public void DeleteJournalEntry(string userId, int entryId, bool isDoctor = false)
        {
            var entry = dbContext.HealthJournals
                .FirstOrDefault(j => j.Id == entryId && (isDoctor
                    ? j.DoctorId == userId
                    : j.PatientId == userId));

            if (entry == null)
            {
                throw new Exception("Journal entry not found.");
            }

            dbContext.HealthJournals.Remove(entry);
            dbContext.SaveChanges();
        }

        public const string DefaultReminderTime = "08:00";

        public void UpdateMyTherapyReminder(string patientId, int therapyId, TherapyReminderRequest request)
        {
            var therapy = dbContext.Therapies
                .FirstOrDefault(t => t.Id == therapyId && t.PatientId == patientId);

            if (therapy == null)
            {
                throw new Exception("Therapy not found.");
            }

            var time = NormalizeReminderTime(request.Time) ?? DefaultReminderTime;

            therapy.ReminderEnabled = request.Enabled;
            therapy.ReminderTitle = NormalizeOptional(request.Title);
            therapy.ReminderMessage = NormalizeOptional(request.Message);
            therapy.ReminderTime = time;
            therapy.ReminderEmailEnabled = request.EmailEnabled;
            therapy.UpdatedAt = DateTime.UtcNow;

            // Ako je vrijeme za danas već prošlo, podsjetnik počinje sutra.
            var now = DateTime.Now;
            therapy.ReminderLastSentDate =
                TimeSpan.Parse(time) <= now.TimeOfDay ? now.Date : null;

            dbContext.SaveChanges();
        }

        private static string? NormalizeOptional(string? value)
        {
            return string.IsNullOrWhiteSpace(value) ? null : value.Trim();
        }

        private static string? NormalizeReminderTime(string? value)
        {
            if (string.IsNullOrWhiteSpace(value))
            {
                return null;
            }

            if (!TimeSpan.TryParseExact(value.Trim(), @"h\:mm", System.Globalization.CultureInfo.InvariantCulture, out var time) &&
                !TimeSpan.TryParseExact(value.Trim(), @"hh\:mm", System.Globalization.CultureInfo.InvariantCulture, out time))
            {
                throw new Exception("Reminder time must be in HH:mm format.");
            }

            return time.ToString(@"hh\:mm");
        }

        public void DeleteTherapy(string patientId, int therapyId)
        {
            var therapy = dbContext.Therapies
                .FirstOrDefault(t => t.Id == therapyId && t.PatientId == patientId);

            if (therapy == null)
            {
                throw new Exception("Therapy not found.");
            }

            dbContext.Therapies.Remove(therapy);
            dbContext.SaveChanges();
        }

        public List<AppointmentModel> GetAppointments(string patientId)
        {
            var appointments = dbContext.Appointments
                .Where(a => a.PatientId == patientId)
                .OrderByDescending(a => a.AppointmentDate)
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
                .ToList();

            // AppointmentDate se u bazi čuva kao UTC, ali EF Core ga učitava kao
            // DateTimeKind.Unspecified, pa JSON serijalizacija ne dodaje "Z" oznaku.
            // Bez nje Flutter klijent tumači vrijeme kao lokalno umjesto UTC, što
            // uzrokuje pomak za razliku vremenske zone (npr. 15:30 prikazano kao 13:30).
            foreach (var appointment in appointments)
            {
                appointment.AppointmentDate = DateTime.SpecifyKind(appointment.AppointmentDate, DateTimeKind.Utc);
            }

            return appointments;
        }

        public List<AppointmentModel> GetDoctorAppointments(string doctorId, DateTime from, DateTime to)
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
                .ToList();

            // AppointmentDate se u bazi čuva kao UTC (vidi napomenu u GetAppointments).
            foreach (var appointment in appointments)
            {
                appointment.AppointmentDate = DateTime.SpecifyKind(appointment.AppointmentDate, DateTimeKind.Utc);
            }

            return appointments;
        }

        public void CancelDoctorAppointment(string doctorId, int appointmentId)
        {
            var appointment = dbContext.Appointments
                .FirstOrDefault(a => a.Id == appointmentId && a.DoctorId == doctorId);

            if (appointment == null)
            {
                throw new Exception("Termin nije pronađen.");
            }

            if (appointment.Status == "Cancelled" || appointment.Status == "Otkazan")
            {
                return;
            }

            appointment.Status = "Otkazan";
            appointment.UpdatedAt = DateTime.UtcNow;
            dbContext.SaveChanges();
        }

        public void CancelMyAppointment(string patientId, int appointmentId)
        {
            var appointment = dbContext.Appointments
                .Include(a => a.Patient)
                .FirstOrDefault(a => a.Id == appointmentId && a.PatientId == patientId);

            if (appointment == null)
            {
                throw new Exception("Termin nije pronađen.");
            }

            if (appointment.Status == "Cancelled" || appointment.Status == "Otkazan")
            {
                return;
            }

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

        public List<NotificationModel> GetDoctorNotifications(string doctorId, int take = 10)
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
                    n.Message == message);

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

            return reminderNotifications
                .OrderByDescending(n => n.CreatedAt)
                .Take(take)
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
                .ToList();
        }

        public List<NotificationModel> GetPatientNotifications(string patientId, int take = 50)
        {
            var now = DateTime.UtcNow;
            var upcomingAppointments = dbContext.Appointments
                .Include(a => a.Doctor)
                .Where(a => a.PatientId == patientId &&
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

                if (!notifications.Any(n => n.Title == title && n.Message == message))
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

            return notifications
                .Where(n => n.Type != "Dismissed")
                .OrderByDescending(n => n.CreatedAt)
                .Take(Math.Clamp(take, 1, 100))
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
                .ToList();
        }

        public void MarkPatientNotificationAsRead(string patientId, int notificationId)
        {
            var notification = dbContext.Notifications
                .FirstOrDefault(n => n.Id == notificationId && n.UserId == patientId);

            if (notification == null)
            {
                throw new Exception("Notification not found.");
            }

            notification.IsRead = true;
            notification.ReadAt = DateTime.UtcNow;
            dbContext.SaveChanges();
        }
        public void DeletePatientNotification(string patientId, int notificationId)
        {
            var notification = dbContext.Notifications
                .FirstOrDefault(n => n.Id == notificationId && n.UserId == patientId);

            if (notification == null)
            {
                throw new Exception("Notification not found.");
            }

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
            {
                throw new Exception("Notification not found.");
            }

            notification.IsRead = true;
            notification.ReadAt = DateTime.UtcNow;
            dbContext.SaveChanges();
        }

        public List<PatientParameterReadingModel> GetLatestParameterReadings(string patientId)
        {
            var latestByKey = dbContext.PatientParameters
                .Include(pp => pp.Parameter)
                .Where(pp => pp.PatientId == patientId && pp.Parameter != null)
                .AsEnumerable()
                .Select(pp => new
                {
                    ParameterKey = ResolveParameterKey(pp.Parameter!.ParameterName),
                    pp.Value,
                    pp.RecordedAt,
                })
                .Where(x => x.ParameterKey != null)
                .GroupBy(x => x.ParameterKey!)
                .Select(g => g.OrderByDescending(x => x.RecordedAt).First())
                .ToDictionary(
                    x => x.ParameterKey!,
                    x => new PatientParameterReadingModel
                    {
                        ParameterKey = x.ParameterKey!,
                        Value = x.Value,
                        RecordedAt = DateTime.SpecifyKind(x.RecordedAt, DateTimeKind.Utc),
                    });

            // HRV se uvijek racuna iz zapisa otkucaja srca, nikad se ne koristi unesena vrijednost.
            latestByKey.Remove(HrvKey);
            var computedHrv = ComputeHrvSeries(GetHeartRateSeries(patientId)).LastOrDefault();
            if (computedHrv != null)
            {
                latestByKey[HrvKey] = computedHrv;
            }

            var orderedKeys = new[]
            {
                "blood_pressure_systolic",
                "blood_pressure_diastolic",
                "heart_rate",
                "heart_rate_variability",
                "oxygen_saturation",
                "body_temperature",
                "body_weight",
                "body_height",
            };

            var result = new List<PatientParameterReadingModel>();
            foreach (var key in orderedKeys)
            {
                if (latestByKey.TryGetValue(key, out var reading))
                {
                    result.Add(reading);
                }
            }

            return result;
        }

        public List<PatientParameterReadingModel> GetParameterReadings(string patientId, string parameterKey, int days)
        {
            var keys = ResolveRequestedKeys(parameterKey);
            var applyDateFilter = days > 0;
            var start = applyDateFilter
                ? DateTime.UtcNow.Date.AddDays(-(days - 1))
                : DateTime.MinValue;

            if (keys.Contains(HrvKey))
            {
                return ComputeHrvSeries(GetHeartRateSeries(patientId))
                    .Where(x => !applyDateFilter || x.RecordedAt >= start)
                    .ToList();
            }

            return dbContext.PatientParameters
                .Include(pp => pp.Parameter)
                .Where(pp => pp.PatientId == patientId && pp.Parameter != null)
                .AsEnumerable()
                .Select(pp => new
                {
                    ParameterKey = ResolveParameterKey(pp.Parameter!.ParameterName),
                    pp.Value,
                    pp.RecordedAt,
                })
                .Where(x => x.ParameterKey != null &&
                            keys.Contains(x.ParameterKey!) &&
                            (!applyDateFilter || x.RecordedAt >= start))
                .OrderBy(x => x.RecordedAt)
                .Select(x => new PatientParameterReadingModel
                {
                    ParameterKey = x.ParameterKey!,
                    Value = x.Value,
                    RecordedAt = DateTime.SpecifyKind(x.RecordedAt, DateTimeKind.Utc),
                })
                .ToList();
        }

        public void AddParameterReading(string patientId, string parameterKey, ParameterReadingInsertRequest request)
        {
            var patientExists = _userManager.Users.OfType<Domain.Entities.Patient>().Any(p => p.Id == patientId);
            if (!patientExists)
            {
                throw new Exception($"Patient with id {patientId} not found");
            }

            var normalizedKey = (parameterKey ?? string.Empty).Trim().ToLowerInvariant();
            var recordedAt = request.RecordedAt?.ToUniversalTime() ?? DateTime.UtcNow;

            if (normalizedKey == HrvKey)
            {
                throw new Exception("Heart rate variability is calculated from heart rate readings and cannot be entered.");
            }

            if (normalizedKey == "blood_pressure")
            {
                if (!request.SecondaryValue.HasValue)
                {
                    throw new Exception("Diastolic value is required for blood pressure.");
                }

                AddSingleParameterReading(patientId, "blood_pressure_systolic", request.Value, recordedAt);
                AddSingleParameterReading(patientId, "blood_pressure_diastolic", request.SecondaryValue.Value, recordedAt);
                return;
            }

            var allowed = new[]
            {
                "blood_pressure_systolic",
                "blood_pressure_diastolic",
                "heart_rate",
                "heart_rate_variability",
                "oxygen_saturation",
                "body_temperature",
                "body_weight",
                "body_height",
            };

            if (!allowed.Contains(normalizedKey))
            {
                throw new Exception("Unsupported parameter key.");
            }

            AddSingleParameterReading(patientId, normalizedKey, request.Value, recordedAt);
        }

        private const string HrvKey = "heart_rate_variability";
        private const int HrvWindowSize = 5;

        private List<(DateTime RecordedAt, decimal Value)> GetHeartRateSeries(string patientId)
        {
            return dbContext.PatientParameters
                .Include(pp => pp.Parameter)
                .Where(pp => pp.PatientId == patientId && pp.Parameter != null)
                .AsEnumerable()
                .Where(pp => ResolveParameterKey(pp.Parameter!.ParameterName) == "heart_rate" && pp.Value > 0)
                .OrderBy(pp => pp.RecordedAt)
                .Select(pp => (pp.RecordedAt, pp.Value))
                .ToList();
        }

        // Procjena HRV-a (RMSSD u ms): otkucaji u minuti se pretvaraju u RR interval (60000 / bpm),
        // a za svaki zapis se racuna korijen srednjeg kvadrata razlika uzastopnih intervala
        // unutar posljednjih HrvWindowSize zapisa.
        private static List<PatientParameterReadingModel> ComputeHrvSeries(
            List<(DateTime RecordedAt, decimal Value)> heartRates)
        {
            var result = new List<PatientParameterReadingModel>();
            for (var i = 1; i < heartRates.Count; i++)
            {
                var from = Math.Max(0, i - HrvWindowSize + 1);
                double sumSquares = 0;
                var count = 0;
                for (var j = from + 1; j <= i; j++)
                {
                    var diff = (60000.0 / (double)heartRates[j].Value) - (60000.0 / (double)heartRates[j - 1].Value);
                    sumSquares += diff * diff;
                    count++;
                }

                result.Add(new PatientParameterReadingModel
                {
                    ParameterKey = HrvKey,
                    Value = Math.Round((decimal)Math.Sqrt(sumSquares / count), 1),
                    RecordedAt = DateTime.SpecifyKind(heartRates[i].RecordedAt, DateTimeKind.Utc),
                });
            }

            return result;
        }

        private static HashSet<string> ResolveRequestedKeys(string parameterKey)
        {
            var normalized = (parameterKey ?? string.Empty).Trim().ToLowerInvariant();
            if (normalized == "blood_pressure")
            {
                return new HashSet<string> { "blood_pressure_systolic", "blood_pressure_diastolic" };
            }

            return new HashSet<string> { normalized };
        }

        private void AddSingleParameterReading(string patientId, string normalizedKey, decimal value, DateTime recordedAt)
        {
            var parameter = dbContext.MedicalParameters
                .AsEnumerable()
                .FirstOrDefault(mp => ResolveParameterKey(mp.ParameterName) == normalizedKey);

            if (parameter == null)
            {
                parameter = new MedicalParameter
                {
                    ParameterName = GetDefaultParameterName(normalizedKey),
                    Unit = GetDefaultUnit(normalizedKey),
                };

                dbContext.MedicalParameters.Add(parameter);
                dbContext.SaveChanges();
            }

            var reading = new PatientParameter
            {
                PatientId = patientId,
                ParameterId = parameter.Id,
                Value = value,
                RecordedAt = recordedAt,
            };

            dbContext.PatientParameters.Add(reading);
            dbContext.SaveChanges();
        }

        private static string GetDefaultParameterName(string parameterKey)
        {
            return parameterKey switch
            {
                "blood_pressure_systolic" => "Krvni pritisak sistolicki",
                "blood_pressure_diastolic" => "Krvni pritisak dijastolicki",
                "heart_rate" => "Otkucaji srca",
                "heart_rate_variability" => "Varijabilnost otkucaja srca",
                "oxygen_saturation" => "Saturacija kisika",
                "body_temperature" => "Tjelesna temperatura",
                "body_weight" => "Tjelesna tezina",
                "body_height" => "Visina",
                _ => parameterKey,
            };
        }

        private static string GetDefaultUnit(string parameterKey)
        {
            return parameterKey switch
            {
                "blood_pressure_systolic" => "mmHg",
                "blood_pressure_diastolic" => "mmHg",
                "heart_rate" => "BPM",
                "heart_rate_variability" => "ms",
                "oxygen_saturation" => "%",
                "body_temperature" => "°C",
                "body_weight" => "kg",
                "body_height" => "cm",
                _ => string.Empty,
            };
        }

        private static string? ResolveParameterKey(string? parameterName)
        {
            if (string.IsNullOrWhiteSpace(parameterName))
            {
                return null;
            }

            var value = NormalizeParameterName(parameterName);

            if (value.Contains("systolic") || value.Contains("sistolicki") || value.Contains("gornji"))
            {
                return "blood_pressure_systolic";
            }

            if (value.Contains("diastolic") || value.Contains("dijastolicki") || value.Contains("donji"))
            {
                return "blood_pressure_diastolic";
            }

            if (value.Contains("hrv") || value.Contains("variability") || value.Contains("varijabilnost"))
            {
                return "heart_rate_variability";
            }

            if (value.Contains("heart rate") || value.Contains("heartrate") || value.Contains("otkucaji") || value.Contains("puls"))
            {
                return "heart_rate";
            }

            if (value.Contains("spo2") || value.Contains("saturacija") || value.Contains("oxygen"))
            {
                return "oxygen_saturation";
            }

            if (value.Contains("temperatura") || value.Contains("temperature"))
            {
                return "body_temperature";
            }

            if (value.Contains("tezina") || value.Contains("weight"))
            {
                return "body_weight";
            }

            if (value.Contains("visina") || value.Contains("height"))
            {
                return "body_height";
            }

            return null;
        }

        private static string NormalizeParameterName(string value)
        {
            return value
                .Trim()
                .ToLowerInvariant()
                .Replace("č", "c")
                .Replace("ć", "c")
                .Replace("š", "s")
                .Replace("ž", "z")
                .Replace("đ", "dj")
                .Replace("_", " ")
                .Replace("-", " ");
        }

        public void AddAppointment(string patientId, string doctorId, AppointmentInsertRequest request)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == patientId);

            if (patient == null)
            {
                throw new Exception($"Patient with id {patientId} not found");
            }

            var doctor = _userManager.Users.OfType<Domain.Entities.Doctor>()
                .FirstOrDefault(d => d.Id == doctorId);

            if (doctor == null)
            {
                throw new Exception("Doctor not found");
            }

            if (request.AppointmentDate <= DateTime.UtcNow)
            {
                throw new Exception("Termin mora biti u budućnosti");
            }

            var doctorIsBusy = dbContext.Appointments.Any(a =>
                a.DoctorId == doctorId &&
                a.AppointmentDate == request.AppointmentDate &&
                a.Status != "Cancelled" &&
                a.Status != "Otkazan");

            if (doctorIsBusy)
            {
                throw new Exception("Doktor je zauzet u odabranom terminu");
            }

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

        public List<DoctorLookupModel> GetDoctorsForAppointments()
        {
            return _userManager.Users
                .OfType<Domain.Entities.Doctor>()
                .Where(d => d.IsActive)
                .OrderBy(d => d.FirstName)
                .ThenBy(d => d.LastName)
                .Select(d => new DoctorLookupModel
                {
                    DoctorId = d.Id,
                    FullName = string.Concat(d.FirstName, " ", d.LastName),
                    Specialization = d.Specialization,
                })
                .ToList();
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
                {
                    available.Add(slotOnHour);
                }

                if (slotOnHalfHour > DateTime.UtcNow && !busySlots.Contains(slotOnHalfHour))
                {
                    available.Add(slotOnHalfHour);
                }
            }

            return available.OrderBy(s => s).ToList();
        }

        public override IQueryable<Domain.Entities.Patient> AddFilter(PatientSearchObject search, IQueryable<Domain.Entities.Patient> query)
        {
            var filteredQuery = base.AddFilter(search, query);

            if (!string.IsNullOrEmpty(search?.NameGTE))
                filteredQuery = filteredQuery.Where(x => x.FirstName.Contains(search.NameGTE));

            return filteredQuery;
        }
    }
}
