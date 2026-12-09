using Domain.Entities;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;

namespace API;

public static class DemoDataExpansion
{
    private const string SeedVersion = "demo-data-expansion-v1";

    public static async Task SeedAsync(ApplicationDbContext db, Patient[] patients, Doctor[] doctors)
    {
        await using var transaction = await db.Database.BeginTransactionAsync();
        if (await db.DemoSeedStates.AnyAsync(state => state.Name == SeedVersion))
            return;

        var today = DateTime.UtcNow.Date;
        var definitions = new (string Name, string Unit)[]
        {
            ("Krvni pritisak sistolicki", "mmHg"),
            ("Krvni pritisak dijastolicki", "mmHg"),
            ("Otkucaji srca", "BPM"),
            ("Saturacija kisika", "%"),
            ("Tjelesna temperatura", "°C"),
            ("Tjelesna tezina", "kg"),
            ("Visina", "cm"),
        };
        var parameters = new List<MedicalParameter>();
        foreach (var (name, unit) in definitions)
        {
            var parameter = await db.MedicalParameters.FirstOrDefaultAsync(p => p.ParameterName == name);
            if (parameter == null)
            {
                parameter = new MedicalParameter { ParameterName = name, Unit = unit };
                db.MedicalParameters.Add(parameter);
            }
            parameters.Add(parameter);
        }

        for (var patientIndex = 0; patientIndex < patients.Length; patientIndex++)
        {
            var patient = patients[patientIndex];
            for (var offset = 90; offset >= 15; offset -= 3)
            {
                var day = (90 - offset) / 3;
                var recordedAt = today.AddDays(-offset).AddHours(9);
                decimal[] values =
                {
                    118 + patientIndex * 3 + day % 8,
                    76 + patientIndex * 2 + day % 5,
                    68 + patientIndex * 3 + day % 9,
                    97 + day % 2,
                    36.5m + day % 3 * 0.1m,
                    68 + patientIndex * 8 + day % 4 * 0.2m,
                    patientIndex == 1 ? 181 : 169 + patientIndex,
                };
                for (var i = 0; i < parameters.Count; i++)
                {
                    db.PatientParameters.Add(new PatientParameter
                    {
                        PatientId = patient.Id,
                        Parameter = parameters[i],
                        Value = values[i],
                        RecordedAt = recordedAt,
                    });
                }
            }

            var journalEntries = new (string Category, string Content)[]
            {
                ("Nutrition", "Demo: danas sam pila dovoljno vode i jela povrće."),
                ("SelfImprovement", "Demo: prošetala sam i odvojila vrijeme za odmor."),
                ("Gratitude", "Demo: zahvalna sam na podršci porodice."),
                ("Supplements", "Demo: uzela sam dodatak vitamina prema uputama."),
            };
            for (var i = 0; i < journalEntries.Length; i++)
            {
                db.HealthJournals.Add(new HealthJournal
                {
                    PatientId = patient.Id,
                    Category = journalEntries[i].Category,
                    Content = journalEntries[i].Content,
                    EntryDate = today.AddDays(-2 - i * 4).AddHours(18),
                });
            }
            db.Notifications.Add(new Notification
            {
                UserId = patient.Id,
                Title = "Demo podsjetnik",
                Message = "Demo podaci: nastavite redovno bilježiti svoja mjerenja.",
                Type = "Info",
                CreatedAt = today.AddDays(-1).AddHours(12),
                SendEmail = false,
            });
        }

        var doctorIds = doctors.Select(d => d.Id).ToArray();
        var existingAppointments = await db.Appointments
            .Where(a => doctorIds.Contains(a.DoctorId)
                        && a.AppointmentDate >= today.AddDays(-90)
                        && a.AppointmentDate < today.AddDays(31)
                        && a.Status != "Otkazan" && a.Status != "Cancelled")
            .Select(a => new { a.DoctorId, a.AppointmentDate })
            .ToListAsync();
        var occupied = existingAppointments.Select(a => (a.DoctorId, a.AppointmentDate)).ToHashSet();
        for (var i = 0; i < 36; i++)
        {
            var doctor = doctors[i % doctors.Length];
            var patient = patients[i % patients.Length];
            var date = today.AddDays(-84 + i * 3).AddHours(9 + i % 6);
            if (!occupied.Add((doctor.Id, date)))
                continue;
            db.Appointments.Add(new Appointment
            {
                PatientId = patient.Id,
                DoctorId = doctor.Id,
                AppointmentDate = date,
                AppointmentType = i % 3 == 0 ? "Prvi pregled" : "Kontrola",
                Status = i % 8 == 0 ? "Otkazan" : date < today ? "Obavljeno" : "Zakazano",
                Location = i % 2 == 0 ? "Ordinacija 1" : "Ordinacija 2",
                Notes = "Demo podaci za prikaz rasporeda i izvještaja.",
            });
        }

        db.Diagnoses.Add(new Diagnosis
        {
            PatientId = patients[2].Id,
            DiagnosisName = "Nedostatak vitamina D",
            Description = "Izmišljena demo dijagnoza.",
            DiagnosedDate = today.AddDays(-45),
            IsActive = true,
            PrescribedBy = $"Dr. {doctors[0].FirstName} {doctors[0].LastName}",
        });
        var vitamin = await db.Medications.FirstOrDefaultAsync(m => m.Name == "Vitamin D");
        if (vitamin == null)
        {
            vitamin = new Medication { Name = "Vitamin D", Dosage = "Vitamin D", Description = "Dodatak vitamina D." };
            db.Medications.Add(vitamin);
        }
        var therapy = new Therapy
        {
            PatientId = patients[2].Id,
            DoctorId = doctors[0].Id,
            Medication = vitamin,
            Dosage = "1000 IU",
            Frequency = "1x dnevno",
            DiseaseType = DiseaseType.Other,
            StartDate = today.AddDays(-45),
            IsActive = true,
            Instructions = "Demo terapija, uzimati uz obrok.",
        };
        db.Therapies.Add(therapy);
        for (var i = 1; i <= 7; i++)
            db.TherapyLogs.Add(new TherapyLog { Therapy = therapy, TakenAt = today.AddDays(-i).AddHours(8), IsTaken = true, Notes = "Demo zapis." });

        db.DemoSeedStates.Add(new DemoSeedState { Name = SeedVersion, AppliedAt = DateTime.UtcNow });
        await db.SaveChangesAsync();
        await transaction.CommitAsync();
    }
}
