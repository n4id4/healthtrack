using Domain.Entities;
using API.Services;
using Application.Services.Patient;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;

namespace HealthTrack.Tests;

public class ReviewerDemoDataSeederTests
{
    [Fact]
    public async Task SeededReviewerProfiles_ProduceValidHeartRiskInput()
    {
        var services = new ServiceCollection();
        services.AddLogging();
        services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(Guid.NewGuid().ToString())
                .ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning)));
        services.AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>();
        using var provider = services.BuildServiceProvider();
        var db = provider.GetRequiredService<ApplicationDbContext>();
        var users = provider.GetRequiredService<UserManager<User>>();
        db.Doctors.Add(new Doctor { Id = "doctor", NormalizedEmail = "DOCTOR@HEALTHTRACK.LOCAL" });
        db.Medications.Add(new Medication { Name = "Losartan" });
        for (var i = 0; i < 5; i++)
            db.Patients.Add(new Patient
            {
                Id = $"reviewer-{i}",
                DateOfBirth = new DateTime(1980, 1, 1, 0, 0, 0, DateTimeKind.Utc),
                Gender = "M"
            });
        await db.SaveChangesAsync();

        var dataService = new HeartRiskPatientDataService(users, new PatientParameterService(db, users));
        var preparation = new HeartRiskInputPreparationService();
        for (var i = 0; i < 5; i++)
        {
            await ReviewerDemoDataSeeder.SeedAsync(db, $"reviewer-{i}");
            var data = await dataService.GetAsync($"reviewer-{i}");
            Assert.NotNull(data);
            var result = preparation.Prepare(data!, DateTime.UtcNow);
            Assert.Empty(result.Errors);
            Assert.NotNull(result.Input);
        }
    }

    [Fact]
    public async Task Seed_OnlyTouchesSelectedPatient_AndDoesNotRepeat()
    {
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning))
            .Options;
        using var db = new ApplicationDbContext(options);
        db.Patients.AddRange(new Patient { Id = "demo" }, new Patient { Id = "other" });
        db.Doctors.Add(new Doctor { Id = "doctor", NormalizedEmail = "DOCTOR@HEALTHTRACK.LOCAL" });
        db.Medications.Add(new Medication { Name = "Losartan" });
        var date = DateTime.UtcNow.Date.AddDays(7).AddHours(9);
        db.Appointments.Add(new Appointment
        {
            PatientId = "other", DoctorId = "doctor", AppointmentDate = date,
            AppointmentType = "Existing", Status = "Zakazano"
        });
        await db.SaveChangesAsync();

        Assert.True(await ReviewerDemoDataSeeder.SeedAsync(db, "demo"));
        Assert.Equal(210, await db.PatientParameters.CountAsync(p => p.PatientId == "demo"));
        Assert.Equal(6, await db.Appointments.CountAsync(a => a.PatientId == "demo"));
        Assert.False(await db.Appointments.AnyAsync(a => a.PatientId == "demo" && a.AppointmentDate == date));
        Assert.Equal(4, await db.HealthJournals.CountAsync(j => j.PatientId == "demo"));
        Assert.Single(await db.Therapies.Where(t => t.PatientId == "demo").ToListAsync());
        Assert.Single(await db.Diagnoses.Where(d => d.PatientId == "demo").ToListAsync());
        Assert.False(await db.PatientParameters.AnyAsync(p => p.PatientId == "other"));

        var deleted = await db.HealthJournals.FirstAsync(j => j.PatientId == "demo");
        db.HealthJournals.Remove(deleted);
        await db.SaveChangesAsync();
        Assert.False(await ReviewerDemoDataSeeder.SeedAsync(db, "demo"));
        Assert.Equal(3, await db.HealthJournals.CountAsync(j => j.PatientId == "demo"));
        Assert.Equal(210, await db.PatientParameters.CountAsync(p => p.PatientId == "demo"));
    }

    [Fact]
    public async Task Seed_RespectsDisabledNotifications()
    {
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning))
            .Options;
        using var db = new ApplicationDbContext(options);
        db.Patients.Add(new Patient { Id = "demo", InAppNotificationsEnabled = false });
        db.Doctors.Add(new Doctor { Id = "doctor", NormalizedEmail = "DOCTOR@HEALTHTRACK.LOCAL" });
        db.Medications.Add(new Medication { Name = "Losartan" });
        await db.SaveChangesAsync();

        await ReviewerDemoDataSeeder.SeedAsync(db, "demo");
        Assert.Empty(await db.Notifications.ToListAsync());
    }
}
