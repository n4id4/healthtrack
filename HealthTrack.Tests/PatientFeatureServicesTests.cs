using API.Controllers;
using API.Services;
using Application.DTOs;
using Application.Services.Patient;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using System.Security.Claims;

namespace HealthTrack.Tests;

public class PatientFeatureServicesTests
{
    private static ServiceProvider CreateProvider()
    {
        var services = new ServiceCollection();
        services.AddLogging();
        services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(Guid.NewGuid().ToString()));
        services.AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>();
        return services.BuildServiceProvider();
    }

    [Fact]
    public void PatientLists_PageAfterFilteringWithStableOrder()
    {
        using var provider = CreateProvider();
        var db = provider.GetRequiredService<ApplicationDbContext>();
        var users = provider.GetRequiredService<UserManager<User>>();
        var day = DateTime.Today;
        db.Patients.AddRange(new Patient { Id = "patient" }, new Patient { Id = "other" });
        db.Doctors.Add(new Doctor { Id = "doctor" });
        var medication = new Medication { Name = "Medicine" };
        db.Medications.Add(medication);
        for (var i = 0; i < 101; i++)
        {
            db.Diagnoses.Add(new Diagnosis { PatientId = "patient", DiagnosisName = "D", DiagnosedDate = day });
            db.Therapies.Add(new Therapy { PatientId = "patient", Medication = medication, Dosage = "T", StartDate = day, IsActive = true });
            db.Appointments.Add(new Appointment
            {
                PatientId = "patient", DoctorId = "doctor", AppointmentDate = day,
                AppointmentType = "Kontrola", Status = "Zakazano"
            });
            db.HealthJournals.Add(new HealthJournal
            {
                PatientId = "patient", Category = "Nutrition", Content = "Entry", EntryDate = day
            });
        }
        db.HealthJournals.Add(new HealthJournal
        {
            PatientId = "other", Category = "Nutrition", Content = "Other", EntryDate = day
        });
        db.SaveChanges();

        var diagnoses = new DiagnosisService(db, users);
        var therapies = new TherapyService(db, users);
        var appointments = new AppointmentService(db, users);
        var journal = new JournalService(db);
        Assert.Equal(101, diagnoses.GetDiagnoses("patient").TotalCount);
        Assert.Equal(100, diagnoses.GetDiagnoses("patient").ResultList.Count);
        Assert.Single(diagnoses.GetDiagnoses("patient", 1).ResultList);
        Assert.Equal(101, therapies.GetMyTherapies("patient").TotalCount);
        Assert.Single(therapies.GetMyTherapies("patient", 1).ResultList);
        Assert.Single(therapies.GetTherapies("patient", 1).ResultList);
        Assert.Equal(101, appointments.GetAppointments("patient").TotalCount);
        Assert.Single(appointments.GetAppointments("patient", 1).ResultList);
        Assert.Single(appointments.GetDoctorAppointments("doctor", day, day.AddDays(1), 1).ResultList);
        Assert.Equal(101, journal.GetJournalEntries("patient", day).TotalCount);
        Assert.Single(journal.GetJournalEntries("patient", day, page: 1).ResultList);
        Assert.Empty(journal.GetJournalEntries("patient", day, page: int.MaxValue).ResultList);
        Assert.Empty(journal.GetJournalEntries("patient", day.AddDays(1)).ResultList);
    }

    [Fact]
    public void DiagnosisAndTherapy_PreservePatientData()
    {
        using var provider = CreateProvider();
        var db = provider.GetRequiredService<ApplicationDbContext>();
        var users = provider.GetRequiredService<UserManager<User>>();
        db.Patients.Add(new Patient { Id = "patient" });
        db.SaveChanges();

        var diagnoses = new DiagnosisService(db, users);
        diagnoses.AddDiagnosis("patient", new DiagnosisInsertRequest { DiagnosisName = "Diagnosis" });
        var diagnosis = Assert.Single(diagnoses.GetDiagnoses("patient").ResultList);
        diagnoses.SetDiagnosisActive("patient", diagnosis.Id, false);
        Assert.False(Assert.Single(diagnoses.GetDiagnoses("patient").ResultList).IsActive);

        var therapies = new TherapyService(db, users);
        therapies.AddTherapy("patient", new TherapyInsertRequest
        {
            TherapyName = "Medication",
            Dosage = "10 mg",
            SideEffects = "Nausea",
            ReminderTime = "08:00"
        });
        var therapy = Assert.Single(therapies.GetMyTherapies("patient").ResultList);
        Assert.Equal("10 mg", therapy.Dosage);
        Assert.Equal("Nausea", therapy.SideEffects);
        Assert.True(therapy.ReminderEnabled);
        therapies.MarkTherapyTaken("patient", therapy.Id, new TherapyTakenRequest { IsTaken = true });
        Assert.True(Assert.Single(therapies.GetMyTherapies("patient").ResultList).TakenToday);
    }

    [Theory]
    [InlineData("Doctor")]
    [InlineData("Patient")]
    public void Appointments_BookForBothRolesAndCancel(string role)
    {
        using var provider = CreateProvider();
        var db = provider.GetRequiredService<ApplicationDbContext>();
        var users = provider.GetRequiredService<UserManager<User>>();
        db.Patients.Add(new Patient { Id = "patient" });
        db.Doctors.Add(new Doctor { Id = "doctor" });
        db.SaveChanges();
        var service = new AppointmentService(db, users);

        service.BookAppointment(role == "Doctor" ? "doctor" : "patient", role,
            new AppointmentBookRequest
            {
                PatientId = "patient",
                DoctorId = "doctor",
                AppointmentDate = DateTime.UtcNow.AddDays(1),
                AppointmentType = "Kontrola"
            });

        var appointment = Assert.Single(service.GetAppointments("patient").ResultList);
        Assert.Single(service.GetDoctorAppointments("doctor", DateTime.UtcNow, DateTime.UtcNow.AddDays(2)).ResultList);
        service.CancelMyAppointment("patient", appointment.Id);
        Assert.Equal("Otkazan", Assert.Single(service.GetAppointments("patient").ResultList).Status);
        Assert.Single(new NotificationService(db).GetDoctorNotifications("doctor").ResultList);
    }

    [Theory]
    [InlineData("Otkazan")]
    [InlineData("Cancelled")]
    public void DoctorCancellation_DoesNotNotifyAgainForCancelledAppointments(string status)
    {
        using var provider = CreateProvider();
        var db = provider.GetRequiredService<ApplicationDbContext>();
        db.Patients.Add(new Patient { Id = "patient" });
        db.Doctors.Add(new Doctor { Id = "doctor" });
        db.Appointments.Add(new Appointment
        {
            PatientId = "patient", DoctorId = "doctor", Status = status,
            AppointmentDate = DateTime.UtcNow.AddDays(1), AppointmentType = "Kontrola"
        });
        db.SaveChanges();
        var appointment = Assert.Single(db.Appointments);
        var service = new AppointmentService(db, provider.GetRequiredService<UserManager<User>>());

        service.CancelDoctorAppointment("doctor", appointment.Id);

        Assert.Equal(status, appointment.Status);
        Assert.Empty(db.Notifications);
    }

    [Fact]
    public void DoctorCancellation_NotifiesOnlyPatientOnceAndRejectsOtherDoctor()
    {
        using var provider = CreateProvider();
        var db = provider.GetRequiredService<ApplicationDbContext>();
        db.Patients.Add(new Patient { Id = "patient" });
        db.Doctors.Add(new Doctor { Id = "doctor", FirstName = "Ana", LastName = "Test" });
        var appointment = new Appointment
        {
            PatientId = "patient", DoctorId = "doctor", Status = "Zakazano",
            AppointmentDate = DateTime.UtcNow.AddDays(1), AppointmentType = "Kontrola"
        };
        db.Appointments.Add(appointment);
        db.SaveChanges();
        var service = new AppointmentService(db, provider.GetRequiredService<UserManager<User>>());

        Assert.Throws<Exception>(() => service.CancelDoctorAppointment("other-doctor", appointment.Id));
        Assert.Equal("Zakazano", appointment.Status);
        Assert.Empty(db.Notifications);
        service.CancelDoctorAppointment("doctor", appointment.Id);
        service.CancelDoctorAppointment("doctor", appointment.Id);

        Assert.Equal("Otkazan", appointment.Status);
        Assert.NotNull(appointment.UpdatedAt);
        var notifications = new NotificationService(db);
        var notification = Assert.Single(notifications.GetPatientNotifications("patient").ResultList);
        Assert.Equal("Doktor je otkazao termin", notification.Title);
        Assert.Contains("Ana Test", notification.Message);
        Assert.False(notification.IsRead);
        Assert.Empty(notifications.GetPatientNotifications("other-patient").ResultList);
        Assert.Single(db.Notifications);
    }

    [Fact]
    public async Task PatientParameterControllerAndHeartRisk_UseSeparatedServices()
    {
        using var provider = CreateProvider();
        var db = provider.GetRequiredService<ApplicationDbContext>();
        var users = provider.GetRequiredService<UserManager<User>>();
        db.Patients.Add(new Patient { Id = "patient" });
        db.Doctors.Add(new Doctor { Id = "doctor", FirstName = "Doctor" });
        db.SaveChanges();

        var parameters = new PatientParameterService(db, users);
        var journal = new JournalService(db);
        var parameterController = new PatientParameterController(parameters);
        parameterController.ControllerContext = new ControllerContext
        {
            HttpContext = new DefaultHttpContext
            {
                User = new ClaimsPrincipal(new ClaimsIdentity(
                    new[] { new Claim(ClaimTypes.NameIdentifier, "patient"), new Claim(ClaimTypes.Role, "Patient") },
                    "test"))
            }
        };

        Assert.IsType<OkObjectResult>(parameterController.AddMyParameterReading(
            "body_weight", new ParameterReadingInsertRequest { Value = 70 }));
        var readings = Assert.IsType<OkObjectResult>(parameterController.GetMyParameterReadings("body_weight", "week"));
        Assert.Single(Assert.IsAssignableFrom<IEnumerable<Application.DTOs.Models.PatientParameterReadingModel>>(readings.Value));

        var today = DateTime.Today;
        var entry = journal.AddJournalEntry("patient", new JournalEntryInsertRequest
        {
            Category = "Nutrition", Content = "Entry", EntryDate = today
        });
        Assert.Single(journal.GetJournalEntries("patient", today).ResultList);
        Assert.Empty(journal.GetJournalEntries("doctor", today, isDoctor: true).ResultList);
        journal.DeleteJournalEntry("patient", entry.Id);
        Assert.Empty(journal.GetJournalEntries("patient", today).ResultList);

        Assert.NotNull(new DoctorProfileService(users).GetDoctorProfile("doctor"));
        var data = await new HeartRiskPatientDataService(users, parameters).GetAsync("patient");
        Assert.NotNull(data);
        Assert.Equal(70, data.Weight!.Value);
    }
}
