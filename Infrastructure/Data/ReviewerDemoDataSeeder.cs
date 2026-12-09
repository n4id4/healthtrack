using Domain.Entities;
using Microsoft.EntityFrameworkCore;

namespace Infrastructure.Data;

public static class ReviewerDemoDataSeeder
{
    public static async Task<bool> SeedAsync(ApplicationDbContext db, string patientId)
    {
        await using var transaction = await db.Database.BeginTransactionAsync();
        var marker = $"reviewer-demo-v1:{patientId}";
        if (await db.DemoSeedStates.AnyAsync(x => x.Name == marker))
            return false;

        var patient = await db.Patients.SingleOrDefaultAsync(p => p.Id == patientId)
            ?? throw new InvalidOperationException("Patient account not found.");
        var doctor = await db.Doctors.SingleOrDefaultAsync(d => d.NormalizedEmail == "DOCTOR@HEALTHTRACK.LOCAL")
            ?? throw new InvalidOperationException("Demo doctor not found. Start the development API first.");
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

        for (var offset = 90; offset >= 1; offset -= 3)
        {
            var day = (90 - offset) / 3;
            decimal[] values = { 120 + day % 8, 78 + day % 5, 68 + day % 9,
                97 + day % 2, 36.5m + day % 3 * 0.1m, 74 + day % 4 * 0.2m, 175 };
            for (var i = 0; i < parameters.Count; i++)
                db.PatientParameters.Add(new PatientParameter
                {
                    PatientId = patient.Id, Parameter = parameters[i], Value = values[i],
                    RecordedAt = today.AddDays(-offset).AddHours(9)
                });
        }

        var entries = new (string Category, string Content)[]
        {
            ("Nutrition", "Demo: danas sam pio dovoljno vode i jeo povrće."),
            ("SelfImprovement", "Demo: prošetao sam i odvojio vrijeme za odmor."),
            ("Gratitude", "Demo: zahvalan sam na podršci porodice."),
            ("Supplements", "Demo: zabilježen je unos vitamina.")
        };
        for (var i = 0; i < entries.Length; i++)
            db.HealthJournals.Add(new HealthJournal
            {
                PatientId = patient.Id, Category = entries[i].Category, Content = entries[i].Content,
                EntryDate = today.AddDays(-2 - i * 4).AddHours(18)
            });

        var occupied = (await db.Appointments.Where(a => a.DoctorId == doctor.Id
            && a.AppointmentDate >= today.AddDays(-90) && a.AppointmentDate < today.AddDays(31)
            && a.Status != "Otkazan" && a.Status != "Cancelled")
            .Select(a => a.AppointmentDate).ToListAsync()).ToHashSet();
        foreach (var offset in new[] { -75, -55, -35, -15, 7, 21 })
        {
            var date = today.AddDays(offset).AddHours(9);
            while (occupied.Contains(date) && date.Hour < 16)
                date = date.AddMinutes(30);
            if (occupied.Contains(date) || date.Hour >= 16)
                continue;
            occupied.Add(date);
            db.Appointments.Add(new Appointment
            {
                PatientId = patient.Id, DoctorId = doctor.Id, AppointmentDate = date,
                AppointmentType = "Kontrola", Status = offset < 0 ? "Obavljeno" : "Zakazano",
                Location = "Ordinacija 1", Notes = "Izmišljeni demo termin."
            });
        }

        db.Diagnoses.Add(new Diagnosis
        {
            PatientId = patient.Id, DiagnosisName = "Demo: povišen krvni pritisak",
            Description = "Izmišljena dijagnoza za demonstraciju; nije medicinski nalaz.",
            DiagnosedDate = today.AddDays(-60), IsActive = true,
            PrescribedBy = $"Dr. {doctor.FirstName} {doctor.LastName}"
        });
        var medication = await db.Medications.FirstOrDefaultAsync(m => m.Name == "Losartan")
            ?? throw new InvalidOperationException("Demo medication not found. Start the development API first.");
        var therapy = new Therapy
        {
            PatientId = patient.Id, DoctorId = doctor.Id, MedicationId = medication.Id,
            Dosage = "Demo: 50 mg", Frequency = "1x dnevno", DiseaseType = DiseaseType.Cardiovascular,
            StartDate = today.AddDays(-60), IsActive = true,
            Instructions = "Izmišljena demo terapija; nije medicinska preporuka.",
            ReminderEnabled = false, ReminderEmailEnabled = false
        };
        db.Therapies.Add(therapy);
        for (var i = 1; i <= 7; i++)
            db.TherapyLogs.Add(new TherapyLog
            {
                Therapy = therapy, TakenAt = today.AddDays(-i).AddHours(8),
                IsTaken = true, Notes = "Izmišljeni demo zapis."
            });

        if (patient.InAppNotificationsEnabled)
            db.Notifications.Add(new Notification
            {
                UserId = patient.Id, Title = "Demo obavijest",
                Message = "Ovaj račun sadrži izmišljene podatke za demonstraciju.",
                Type = "Info", SendEmail = false, CreatedAt = today.AddDays(-1).AddHours(12)
            });
        db.DemoSeedStates.Add(new DemoSeedState { Name = marker, AppliedAt = DateTime.UtcNow });
        await db.SaveChangesAsync();
        await transaction.CommitAsync();
        return true;
    }
}
