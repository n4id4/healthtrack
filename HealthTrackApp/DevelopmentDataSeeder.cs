using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace API;

public static class DevelopmentDataSeeder
{
    public const string DemoPassword = "HealthTrackDemo2026!";

    private const string SeedMarker = "HealthTrack demo seed v1";

    public static async Task SeedAsync(IServiceProvider services)
    {
        var dbContext = services.GetRequiredService<ApplicationDbContext>();
        var userManager = services.GetRequiredService<UserManager<User>>();
        var roleManager = services.GetRequiredService<RoleManager<IdentityRole>>();

        await EnsureRoleAsync(roleManager, "Doctor");
        await EnsureRoleAsync(roleManager, "Patient");
        await EnsureRoleAsync(roleManager, "Admin");

        var doctor = await EnsureUserAsync(
            userManager,
            new Doctor
            {
                UserName = "doctor@healthtrack.local",
                Email = "doctor@healthtrack.local",
                FirstName = "Marko",
                LastName = "Markovic",
                DateOfBirth = new DateTime(1980, 4, 12, 0, 0, 0, DateTimeKind.Utc),
                Address = "Sarajevo",
                PhoneNumber = "+38761000101",
                Specialization = "Kardiologija",
                Department = "Interna medicina",
            },
            "Doctor");

        var secondDoctor = await EnsureUserAsync(
            userManager,
            new Doctor
            {
                UserName = "doctor2@healthtrack.local",
                Email = "doctor2@healthtrack.local",
                FirstName = "Lejla",
                LastName = "Hadzic",
                DateOfBirth = new DateTime(1985, 8, 23, 0, 0, 0, DateTimeKind.Utc),
                Address = "Mostar",
                PhoneNumber = "+38761000102",
                Specialization = "Endokrinologija",
                Department = "Interna medicina",
            },
            "Doctor");

        var patient = await EnsureUserAsync(
            userManager,
            new Patient
            {
                UserName = "patient@healthtrack.local",
                Email = "patient@healthtrack.local",
                FirstName = "Amina",
                LastName = "Kovacevic",
                DateOfBirth = new DateTime(1992, 3, 14, 0, 0, 0, DateTimeKind.Utc),
                Address = "Sarajevo",
                PhoneNumber = "+38761000201",
                Gender = "Žensko",
                EmergencyContact = "+38761000202",
                BloodType = "A+",
            },
            "Patient");

        var secondPatient = await EnsureUserAsync(
            userManager,
            new Patient
            {
                UserName = "patient2@healthtrack.local",
                Email = "patient2@healthtrack.local",
                FirstName = "Emir",
                LastName = "Basic",
                DateOfBirth = new DateTime(1975, 11, 5, 0, 0, 0, DateTimeKind.Utc),
                Address = "Tuzla",
                PhoneNumber = "+38761000203",
                Gender = "Muško",
                EmergencyContact = "+38761000204",
                BloodType = "O+",
            },
            "Patient");

        var thirdPatient = await EnsureUserAsync(
            userManager,
            new Patient
            {
                UserName = "patient3@healthtrack.local",
                Email = "patient3@healthtrack.local",
                FirstName = "Sara",
                LastName = "Dedic",
                DateOfBirth = new DateTime(2001, 1, 29, 0, 0, 0, DateTimeKind.Utc),
                Address = "Zenica",
                PhoneNumber = "+38761000205",
                Gender = "Žensko",
                EmergencyContact = "+38761000206",
                BloodType = "B+",
            },
            "Patient");

        await EnsureUserAsync(
            userManager,
            new User
            {
                UserName = "admin@healthtrack.local",
                Email = "admin@healthtrack.local",
                FirstName = "HealthTrack",
                LastName = "Admin",
                DateOfBirth = new DateTime(1980, 1, 1, 0, 0, 0, DateTimeKind.Utc),
                Address = "Sarajevo",
            },
            "Admin");

        if (await dbContext.Appointments.AnyAsync(appointment => appointment.Notes == SeedMarker))
        {
            await DemoDataExpansion.SeedAsync(dbContext, new[] { patient, secondPatient, thirdPatient }, new[] { doctor, secondDoctor });
            return;
        }

        await using var transaction = await dbContext.Database.BeginTransactionAsync();

        var parameterDefinitions = new (string Key, string Name, string Unit)[]
        {
            ("blood_pressure_systolic", "Krvni pritisak sistolicki", "mmHg"),
            ("blood_pressure_diastolic", "Krvni pritisak dijastolicki", "mmHg"),
            ("heart_rate", "Otkucaji srca", "BPM"),
            ("heart_rate_variability", "Varijabilnost otkucaja srca", "ms"),
            ("oxygen_saturation", "Saturacija kisika", "%"),
            ("body_temperature", "Tjelesna temperatura", "°C"),
            ("body_weight", "Tjelesna tezina", "kg"),
            ("body_height", "Visina", "cm"),
        };

        var parameters = new Dictionary<string, MedicalParameter>();
        foreach (var definition in parameterDefinitions)
        {
            var medicalParameter = await dbContext.MedicalParameters
                .FirstOrDefaultAsync(item => item.ParameterName == definition.Name);

            if (medicalParameter == null)
            {
                medicalParameter = new MedicalParameter
                {
                    ParameterName = definition.Name,
                    Unit = definition.Unit,
                };
                dbContext.MedicalParameters.Add(medicalParameter);
            }

            parameters[definition.Key] = medicalParameter;
        }

        await dbContext.SaveChangesAsync();

        var patients = new[] { patient, secondPatient, thirdPatient };
        var today = DateTime.UtcNow.Date;
        for (var patientIndex = 0; patientIndex < patients.Length; patientIndex++)
        {
            for (var dayOffset = 13; dayOffset >= 0; dayOffset--)
            {
                var day = 13 - dayOffset;
                var recordedAt = today.AddDays(-dayOffset).AddHours(9);
                var values = new Dictionary<string, decimal>
                {
                    ["blood_pressure_systolic"] = 118m + day % 5 + patientIndex * 3,
                    ["blood_pressure_diastolic"] = 76m + day % 4 + patientIndex * 2,
                    ["heart_rate"] = 68m + day % 8 + patientIndex * 3,
                    ["heart_rate_variability"] = 42m + day % 7,
                    ["oxygen_saturation"] = 97m + day % 2,
                    ["body_temperature"] = 36.5m + (day % 3) * 0.1m,
                    ["body_weight"] = 68m + patientIndex * 8 + day % 3 * 0.2m,
                    ["body_height"] = patientIndex == 1 ? 181m : 169m + patientIndex,
                };

                foreach (var value in values)
                {
                    dbContext.PatientParameters.Add(new PatientParameter
                    {
                        PatientId = patients[patientIndex].Id,
                        ParameterId = parameters[value.Key].Id,
                        Value = value.Value,
                        RecordedAt = recordedAt,
                    });
                }
            }
        }

        dbContext.Diagnoses.AddRange(
            new Diagnosis
            {
                PatientId = patient.Id,
                DiagnosisName = "Povišen krvni pritisak",
                Description = "Demo dijagnoza za testiranje kartona pacijenta.",
                DiagnosedDate = today.AddDays(-30),
                IsActive = true,
                PrescribedBy = $"Dr. {doctor.FirstName} {doctor.LastName}",
            },
            new Diagnosis
            {
                PatientId = secondPatient.Id,
                DiagnosisName = "Dijabetes tip 2",
                Description = "Demo dijagnoza za testiranje terapije i mjerenja.",
                DiagnosedDate = today.AddDays(-90),
                IsActive = true,
                PrescribedBy = $"Dr. {secondDoctor.FirstName} {secondDoctor.LastName}",
            });

        var losartan = await EnsureMedicationAsync(dbContext, "Losartan", "Lijek za kontrolu krvnog pritiska.", "Vrtoglavica");
        var vitaminD = await EnsureMedicationAsync(dbContext, "Vitamin D", "Dodatak vitamina D.", null);
        var metformin = await EnsureMedicationAsync(dbContext, "Metformin", "Terapija za regulaciju šećera.", "Mučnina");

        dbContext.Therapies.AddRange(
            new Therapy
            {
                PatientId = patient.Id,
                DoctorId = doctor.Id,
                Medication = losartan,
                Dosage = "50 mg",
                Frequency = "1x dnevno",
                DiseaseType = DiseaseType.Cardiovascular,
                StartDate = today.AddDays(-30),
                IsActive = true,
                Instructions = "Uzimati ujutro uz čašu vode.",
            },
            new Therapy
            {
                PatientId = patient.Id,
                DoctorId = doctor.Id,
                Medication = vitaminD,
                Dosage = "1000 IU",
                Frequency = "1x dnevno",
                DiseaseType = DiseaseType.Other,
                StartDate = today.AddDays(-60),
                EndDate = today.AddDays(-5),
                IsActive = false,
                Instructions = "Završena demo terapija.",
            },
            new Therapy
            {
                PatientId = secondPatient.Id,
                DoctorId = secondDoctor.Id,
                Medication = metformin,
                Dosage = "500 mg",
                Frequency = "2x dnevno",
                DiseaseType = DiseaseType.Endocrine,
                StartDate = today.AddDays(-14),
                IsActive = true,
                Instructions = "Uzimati uz obrok.",
            });

        dbContext.Appointments.AddRange(
            new Appointment
            {
                PatientId = patient.Id,
                DoctorId = doctor.Id,
                AppointmentDate = today.AddDays(1).AddHours(9),
                AppointmentType = "Kontrola",
                Status = "Zakazano",
                Location = "Ordinacija 1",
                Notes = SeedMarker,
            },
            new Appointment
            {
                PatientId = secondPatient.Id,
                DoctorId = secondDoctor.Id,
                AppointmentDate = today.AddDays(2).AddHours(10).AddMinutes(30),
                AppointmentType = "Kontrola",
                Status = "Zakazano",
                Location = "Ordinacija 2",
                Notes = "Demo termin za testiranje rasporeda.",
            },
            new Appointment
            {
                PatientId = thirdPatient.Id,
                DoctorId = doctor.Id,
                AppointmentDate = today.AddDays(-2).AddHours(11),
                AppointmentType = "Prvi pregled",
                Status = "Obavljeno",
                Location = "Ordinacija 1",
                Notes = "Demo završeni termin.",
            });

        dbContext.TherapyLogs.Add(new TherapyLog
        {
            TherapyId = 0,
            TakenAt = DateTime.UtcNow.AddHours(-2),
            IsTaken = true,
            Notes = "Demo doza uzeta danas.",
            Therapy = dbContext.Therapies.Local.First(therapy => therapy.PatientId == patient.Id && therapy.Medication == losartan),
        });

        dbContext.Notifications.Add(new Notification
        {
            UserId = doctor.Id,
            Title = "Demo obavijest",
            Message = "Ova obavijest služi za testiranje pregleda i označavanja kao pročitano.",
            Type = "Reminder",
            IsRead = false,
            SendEmail = false,
        });

        await dbContext.SaveChangesAsync();
        await transaction.CommitAsync();
        await DemoDataExpansion.SeedAsync(dbContext, patients, new[] { doctor, secondDoctor });
    }

    private static async Task EnsureRoleAsync(RoleManager<IdentityRole> roleManager, string role)
    {
        if (await roleManager.RoleExistsAsync(role))
        {
            return;
        }

        var result = await roleManager.CreateAsync(new IdentityRole(role));
        if (!result.Succeeded)
        {
            throw new InvalidOperationException(string.Join("; ", result.Errors.Select(error => error.Description)));
        }
    }

    private static async Task<TUser> EnsureUserAsync<TUser>(
        UserManager<User> userManager,
        TUser candidate,
        string role)
        where TUser : User
    {
        var existing = await userManager.FindByEmailAsync(candidate.Email!);
        TUser user;

        if (existing is TUser matchingUser)
        {
            user = matchingUser;
        }
        else if (existing != null)
        {
            throw new InvalidOperationException($"Demo account {candidate.Email} has an unexpected user type.");
        }
        else
        {
            var result = await userManager.CreateAsync(candidate, DemoPassword);
            if (!result.Succeeded)
            {
                throw new InvalidOperationException(string.Join("; ", result.Errors.Select(error => error.Description)));
            }

            user = candidate;
        }

        var roles = await userManager.GetRolesAsync(user);
        if (!roles.Contains(role, StringComparer.OrdinalIgnoreCase))
        {
            var result = await userManager.AddToRoleAsync(user, role);
            if (!result.Succeeded)
            {
                throw new InvalidOperationException(string.Join("; ", result.Errors.Select(error => error.Description)));
            }
        }

        return user;
    }

    private static async Task<Medication> EnsureMedicationAsync(
        ApplicationDbContext dbContext,
        string name,
        string description,
        string? sideEffects)
    {
        var medication = await dbContext.Medications.FirstOrDefaultAsync(item => item.Name == name);
        if (medication != null)
        {
            return medication;
        }

        medication = new Medication
        {
            Name = name,
            Description = description,
            SideEffects = sideEffects,
            Dosage = name,
            CreatedAt = DateTime.UtcNow,
        };
        dbContext.Medications.Add(medication);
        return medication;
    }
}