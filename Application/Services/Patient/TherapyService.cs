using Application.DTOs;
using Application.DTOs.Models;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using System.Data;

namespace Application.Services.Patient
{
    public class TherapyService : ITherapyService
    {
        private readonly ApplicationDbContext dbContext;
        private readonly UserManager<User> _userManager;

        public TherapyService(ApplicationDbContext dbContext, UserManager<User> userManager)
        {
            this.dbContext = dbContext;
            _userManager = userManager;
        }

        public void AddTherapy(string patientId, TherapyInsertRequest request)
        {
            using var transaction = dbContext.Database.IsRelational()
                ? dbContext.Database.BeginTransaction(IsolationLevel.Serializable) : null;
            AddTherapyCore(patientId, request);
            transaction?.Commit();
        }

        private void AddTherapyCore(string patientId, TherapyInsertRequest request)
        {
            var patient = _userManager.Users.OfType<Domain.Entities.Patient>()
                .FirstOrDefault(p => p.Id == patientId);

            if (patient == null)
                throw new Exception($"Patient with id {patientId} not found");

            var normalizedTherapyName = request.TherapyName?.Trim();
            if (string.IsNullOrWhiteSpace(normalizedTherapyName))
                throw new Exception("Therapy name is required");

            var normalizedName = normalizedTherapyName.ToUpperInvariant();
            var medication = dbContext.Medications
                .FirstOrDefault(m => m.Name.ToUpper() == normalizedName);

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
            else if (request.SideEffects != null &&
                     NormalizeOptional(request.SideEffects) != NormalizeOptional(medication.SideEffects))
            {
                throw new MedicationCatalogConflictException("Nuspojave postojećeg lijeka nije moguće mijenjati kroz terapiju.");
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

        public PagedResult<TherapyModel> GetTherapies(string patientId, int page = 0, int pageSize = 100)
        {
            return dbContext.Therapies
                .Where(t => t.PatientId == patientId)
                .OrderByDescending(t => t.StartDate)
                .ThenByDescending(t => t.Id)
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
                .ToPage(page, pageSize);
        }

        public PagedResult<PatientTherapyModel> GetMyTherapies(string patientId, int page = 0, int pageSize = 100)
        {
            var dayStart = DateTime.UtcNow.Date;
            var dayEnd = dayStart.AddDays(1);

            return dbContext.Therapies
                .Where(t => t.PatientId == patientId && t.IsActive)
                .OrderByDescending(t => t.StartDate)
                .ThenByDescending(t => t.Id)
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
                .ToPage(page, pageSize);
        }

        public void MarkTherapyTaken(string patientId, int therapyId, TherapyTakenRequest request)
        {
            var therapy = dbContext.Therapies
                .FirstOrDefault(t => t.Id == therapyId && t.PatientId == patientId);

            if (therapy == null)
                throw new Exception("Therapy not found.");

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
            using var transaction = dbContext.Database.IsRelational()
                ? dbContext.Database.BeginTransaction(IsolationLevel.Serializable) : null;
            var result = UpdateTherapyCore(patientId, therapyId, request);
            transaction?.Commit();
            return result;
        }

        private TherapyModel UpdateTherapyCore(string patientId, int therapyId, TherapyUpdateRequest request)
        {
            var therapy = dbContext.Therapies
                .Include(t => t.Medication)
                .FirstOrDefault(t => t.Id == therapyId && t.PatientId == patientId);

            if (therapy == null)
                throw new Exception("Therapy not found.");

            var normalizedTherapyName = request.TherapyName?.Trim();
            if (string.IsNullOrWhiteSpace(normalizedTherapyName))
            {
                throw new Exception("Therapy name is required.");
            }

            var normalizedName = normalizedTherapyName.ToUpperInvariant();
            var medication = dbContext.Medications
                .FirstOrDefault(m => m.Name.ToUpper() == normalizedName);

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
            else if (request.SideEffects != null &&
                     NormalizeOptional(request.SideEffects) != NormalizeOptional(medication.SideEffects))
            {
                throw new MedicationCatalogConflictException("Nuspojave postojećeg lijeka nije moguće mijenjati kroz terapiju.");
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

        public const string DefaultReminderTime = "08:00";

        public void UpdateMyTherapyReminder(string patientId, int therapyId, TherapyReminderRequest request)
        {
            var therapy = dbContext.Therapies
                .FirstOrDefault(t => t.Id == therapyId && t.PatientId == patientId);

            if (therapy == null)
                throw new Exception("Therapy not found.");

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
                return null;

            if (!TimeSpan.TryParseExact(value.Trim(), @"h\:mm", System.Globalization.CultureInfo.InvariantCulture, out var time) &&
                !TimeSpan.TryParseExact(value.Trim(), @"hh\:mm", System.Globalization.CultureInfo.InvariantCulture, out time))
                throw new Exception("Reminder time must be in HH:mm format.");

            return time.ToString(@"hh\:mm");
        }

        public void DeleteTherapy(string patientId, int therapyId)
        {
            var therapy = dbContext.Therapies
                .FirstOrDefault(t => t.Id == therapyId && t.PatientId == patientId);

            if (therapy == null)
                throw new Exception("Therapy not found.");

            dbContext.Therapies.Remove(therapy);
            dbContext.SaveChanges();
        }

    }
}
