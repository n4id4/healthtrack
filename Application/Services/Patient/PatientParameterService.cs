using Application.DTOs;
using Application.DTOs.Models;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Application.Services.Patient
{
    public class PatientParameterService : IPatientParameterService
    {
        private readonly ApplicationDbContext dbContext;
        private readonly UserManager<User> _userManager;

        public PatientParameterService(ApplicationDbContext dbContext, UserManager<User> userManager)
        {
            this.dbContext = dbContext;
            _userManager = userManager;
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
                latestByKey[HrvKey] = computedHrv;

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
                    result.Add(reading);
            }

            return result;
        }

        public List<PatientParameterReadingModel> GetParameterReadings(string patientId, string parameterKey, string? period)
        {
            var days = (period ?? "week").Trim().ToLowerInvariant() switch
            {
                "all" => 0,
                "month" => 31,
                "year" => 366,
                _ => 7,
            };

            return GetParameterReadings(patientId, parameterKey, days);
        }

        public List<PatientParameterReadingModel> GetParameterReadings(string patientId, string parameterKey, int days)
        {
            var keys = ResolveRequestedKeys(parameterKey);
            var applyDateFilter = days > 0;
            var start = applyDateFilter
                ? DateTime.UtcNow.Date.AddDays(-(days - 1))
                : DateTime.MinValue;

            if (keys.Contains(HrvKey))
                return ComputeHrvSeries(GetHeartRateSeries(patientId))
                    .Where(x => !applyDateFilter || x.RecordedAt >= start)
                    .ToList();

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
                throw new Exception($"Patient with id {patientId} not found");

            var normalizedKey = (parameterKey ?? string.Empty).Trim().ToLowerInvariant();
            var recordedAt = request.RecordedAt?.ToUniversalTime() ?? DateTime.UtcNow;

            if (normalizedKey == HrvKey)
                throw new Exception("Heart rate variability is calculated from heart rate readings and cannot be entered.");

            if (normalizedKey == "blood_pressure")
            {
                if (!request.SecondaryValue.HasValue)
                    throw new Exception("Diastolic value is required for blood pressure.");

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
                return new HashSet<string> { "blood_pressure_systolic", "blood_pressure_diastolic" };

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
                return null;

            var value = NormalizeParameterName(parameterName);

            if (value.Contains("systolic") || value.Contains("sistolicki") || value.Contains("gornji"))
                return "blood_pressure_systolic";

            if (value.Contains("diastolic") || value.Contains("dijastolicki") || value.Contains("donji"))
                return "blood_pressure_diastolic";

            if (value.Contains("hrv") || value.Contains("variability") || value.Contains("varijabilnost"))
                return "heart_rate_variability";

            if (value.Contains("heart rate") || value.Contains("heartrate") || value.Contains("otkucaji") || value.Contains("puls"))
                return "heart_rate";

            if (value.Contains("spo2") || value.Contains("saturacija") || value.Contains("oxygen"))
                return "oxygen_saturation";

            if (value.Contains("temperatura") || value.Contains("temperature"))
                return "body_temperature";

            if (value.Contains("tezina") || value.Contains("weight"))
                return "body_weight";

            if (value.Contains("visina") || value.Contains("height"))
                return "body_height";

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

    }
}
