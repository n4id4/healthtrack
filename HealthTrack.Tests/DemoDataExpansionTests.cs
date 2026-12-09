using API;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;

namespace HealthTrack.Tests;

public class DemoDataExpansionTests
{
    [Fact]
    public async Task Seed_AddsDemoDataOnce_WithoutChangingOtherPatients()
    {
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning))
            .Options;
        using var db = new ApplicationDbContext(options);
        var patients = Enumerable.Range(1, 3).Select(i => new Patient { Id = $"patient-{i}" }).ToArray();
        var doctors = Enumerable.Range(1, 2).Select(i => new Doctor { Id = $"doctor-{i}" }).ToArray();
        db.Patients.AddRange(patients);
        db.Patients.Add(new Patient { Id = "other" });
        db.Doctors.AddRange(doctors);
        var collision = DateTime.UtcNow.Date.AddDays(-84).AddHours(9);
        db.Appointments.Add(new Appointment
        {
            PatientId = "other", DoctorId = doctors[0].Id, AppointmentDate = collision,
            AppointmentType = "Existing", Status = "Zakazano"
        });
        await db.SaveChangesAsync();

        await DemoDataExpansion.SeedAsync(db, patients, doctors);
        Assert.Equal(3 * 26 * 7, await db.PatientParameters.CountAsync());
        Assert.Equal(12, await db.HealthJournals.CountAsync());
        Assert.Single(await db.Diagnoses.Where(d => d.PatientId == patients[2].Id).ToListAsync());
        Assert.Single(await db.Therapies.Where(t => t.PatientId == patients[2].Id).ToListAsync());
        Assert.Equal(7, await db.TherapyLogs.CountAsync());
        Assert.Equal(3, await db.Notifications.CountAsync());
        Assert.Single(await db.Appointments.Where(a => a.DoctorId == doctors[0].Id && a.AppointmentDate == collision).ToListAsync());
        Assert.False(await db.PatientParameters.AnyAsync(p => p.PatientId == "other"));
        Assert.False(await db.HealthJournals.AnyAsync(j => j.PatientId == "other"));
        var appointmentCount = await db.Appointments.CountAsync();
        var deletedJournal = await db.HealthJournals.FirstAsync();
        db.HealthJournals.Remove(deletedJournal);
        await db.SaveChangesAsync();

        await DemoDataExpansion.SeedAsync(db, patients, doctors);
        Assert.Equal(3 * 26 * 7, await db.PatientParameters.CountAsync());
        Assert.Equal(11, await db.HealthJournals.CountAsync());
        Assert.Equal(appointmentCount, await db.Appointments.CountAsync());
        Assert.Single(await db.DemoSeedStates.ToListAsync());
    }
}
