using API.Controllers;
using API.DTOs;
using API.Services;
using Application.DTOs;
using Application.Services.Patient;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using System.Net;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text.Encodings.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.Extensions.Logging;

namespace HealthTrack.Tests;

public class NotificationPreferenceTests
{
    [Fact]
    public async Task PreferenceEndpoints_RequirePatientRole_AndRejectMissingValue()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        var database = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(o => o.UseInMemoryDatabase(database));
        builder.Services.AddScoped<INotificationService, NotificationService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(NotificationController).Assembly);
        builder.Services.AddAuthentication("Test")
            .AddScheme<AuthenticationSchemeOptions, TestAuthenticationHandler>("Test", _ => { });
        builder.Services.AddAuthorization();
        await using var app = builder.Build();
        app.UseAuthentication();
        app.UseAuthorization();
        app.MapControllers();
        await app.StartAsync();
        using (var scope = app.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            db.Patients.Add(new Patient { Id = "patient" });
            await db.SaveChangesAsync();
        }
        var addresses = app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>()!;
        using var client = new HttpClient { BaseAddress = new Uri(Assert.Single(addresses.Addresses)) };
        const string url = "/api/Notification/patient/preference";
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(url)).StatusCode);
        client.DefaultRequestHeaders.Add("X-Test-Role", "Doctor");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(url)).StatusCode);
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Patient");
        Assert.True((await client.GetFromJsonAsync<NotificationPreferenceResponse>(url))!.Enabled);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PutAsJsonAsync(url, new { })).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.PutAsJsonAsync(url, new { enabled = false })).StatusCode);
        Assert.False((await client.GetFromJsonAsync<NotificationPreferenceResponse>(url))!.Enabled);
    }

    [Fact]
    public async Task Preference_IsPatientSpecific_AndExistingNotificationsRemain()
    {
        await using var db = CreateDb();
        db.Patients.AddRange(new Patient { Id = "one" }, new Patient { Id = "two" });
        db.Doctors.Add(new Doctor { Id = "doctor" });
        db.Appointments.Add(new Appointment
        {
            PatientId = "one", DoctorId = "doctor", AppointmentDate = DateTime.UtcNow.AddDays(1),
            AppointmentType = "Checkup", Status = "Scheduled"
        });
        db.Notifications.Add(new Notification { UserId = "one", Title = "Old", Message = "Old", Type = "Reminder" });
        await db.SaveChangesAsync();
        var service = new NotificationService(db);
        Assert.True(await service.GetPatientPreferenceAsync("one", default));
        Assert.False(await service.SetPatientPreferenceAsync("one", false, default));
        db.ChangeTracker.Clear();
        Assert.False(await service.GetPatientPreferenceAsync("one", default));
        Assert.True(await service.GetPatientPreferenceAsync("two", default));
        Assert.Null(await service.SetPatientPreferenceAsync("missing", true, default));
        Assert.Equal("Old", Assert.Single(service.GetPatientNotifications("one").ResultList).Title);
        Assert.Single(db.Notifications);
        Assert.True(await service.SetPatientPreferenceAsync("one", true, default));
        Assert.Equal(2, service.GetPatientNotifications("one").ResultList.Count);
    }

    [Fact]
    public async Task Controller_UsesAuthenticatedPatient_NotAnotherPatient()
    {
        await using var db = CreateDb();
        db.Patients.AddRange(new Patient { Id = "one" }, new Patient { Id = "two" });
        await db.SaveChangesAsync();
        var controller = new NotificationController(new NotificationService(db))
        {
            ControllerContext = new ControllerContext
            {
                HttpContext = new DefaultHttpContext
                {
                    User = new ClaimsPrincipal(new ClaimsIdentity(
                        new[] { new Claim(ClaimTypes.NameIdentifier, "one") }, "test"))
                }
            }
        };
        var result = await controller.SetPatientPreference(new UpdateNotificationPreferenceRequest { Enabled = false }, default);
        Assert.False(Assert.IsType<NotificationPreferenceResponse>(Assert.IsType<OkObjectResult>(result.Result).Value).Enabled);
        Assert.True((await db.Patients.SingleAsync(p => p.Id == "two")).InAppNotificationsEnabled);
    }

    [Theory]
    [InlineData(false, false)]
    [InlineData(true, false)]
    [InlineData(true, true)]
    public async Task AppointmentReminder_OptOutPreservesEmail(bool sendEmail, bool queue)
    {
        await using var db = CreateDb();
        db.Patients.Add(new Patient { Id = "patient", Email = "patient@example.test", InAppNotificationsEnabled = false });
        db.Doctors.Add(new Doctor { Id = "doctor" });
        db.Appointments.Add(new Appointment { Id = 1, PatientId = "patient", DoctorId = "doctor", AppointmentType = "Checkup" });
        await db.SaveChangesAsync();
        db.ChangeTracker.Clear();
        var sender = new RecordingSender();
        var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["AppointmentEmailQueue:Enabled"] = queue.ToString()
        }).Build();
        var service = new AppointmentReminderService(db, sender, NullLogger<AppointmentReminderService>.Instance, config);
        var status = await service.SendAsync("doctor", 1, new AppointmentReminderRequest { SendEmail = sendEmail }, default);
        Assert.Equal(!sendEmail ? AppointmentReminderStatus.Suppressed :
            queue ? AppointmentReminderStatus.SuppressedQueued : AppointmentReminderStatus.SuppressedSent, status);
        Assert.Empty(db.Notifications);
        Assert.Equal(sendEmail && queue ? 1 : 0, await db.AppointmentEmailOutbox.CountAsync());
        Assert.Equal(sendEmail && !queue, sender.Called);
    }

    [Fact]
    public void DoctorCancellation_StillCancels_WhenPatientOptedOut()
    {
        using var provider = new ServiceCollection().AddLogging()
            .AddDbContext<ApplicationDbContext>(o => o.UseInMemoryDatabase(Guid.NewGuid().ToString()))
            .AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>()
            .Services.BuildServiceProvider();
        var db = provider.GetRequiredService<ApplicationDbContext>();
        db.Patients.Add(new Patient { Id = "patient", InAppNotificationsEnabled = false });
        db.Doctors.Add(new Doctor { Id = "doctor" });
        var appointment = new Appointment { PatientId = "patient", DoctorId = "doctor", Status = "Scheduled", AppointmentType = "Checkup" };
        db.Appointments.Add(appointment);
        db.SaveChanges();
        db.ChangeTracker.Clear();
        new AppointmentService(db, provider.GetRequiredService<UserManager<User>>()).CancelDoctorAppointment("doctor", appointment.Id);
        Assert.Equal("Otkazan", db.Appointments.Single().Status);
        Assert.Empty(db.Notifications);
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task HeartRiskRecommendation_PreservesEmailAndRecommendation(bool enabled)
    {
        await using var db = CreateDb();
        db.Patients.Add(new Patient
        {
            Id = "patient", Email = "patient@example.test", HeartRiskEmailEnabled = true,
            InAppNotificationsEnabled = enabled
        });
        await db.SaveChangesAsync();
        var sender = new RecordingSender();
        var service = new HeartRiskRecommendationService(db,
            Options.Create(new HeartRiskOptions { ModerateThreshold = 0.1f, HighThreshold = 0.2f, DuplicateWindowDays = 1 }),
            sender, NullLogger<HeartRiskRecommendationService>.Instance);
        var outcome = await service.CreateAsync("patient", 0.3f);
        Assert.True(outcome.Created);
        Assert.True(sender.Called);
        Assert.Single(db.Recommendations);
        Assert.Equal(enabled ? 1 : 0, await db.Notifications.CountAsync());
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task TherapyReminder_PreservesEmailAndSchedule(bool enabled)
    {
        var database = Guid.NewGuid().ToString();
        var sender = new RecordingSender();
        using var provider = new ServiceCollection()
            .AddDbContext<ApplicationDbContext>(o => o.UseInMemoryDatabase(database))
            .AddSingleton<IEmailSender>(sender)
            .BuildServiceProvider();
        using (var scope = provider.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            db.Patients.Add(new Patient { Id = "patient", Email = "patient@example.test", InAppNotificationsEnabled = enabled });
            db.Medications.Add(new Medication { Id = 1, Name = "Medication" });
            db.Therapies.Add(new Therapy
            {
                PatientId = "patient", MedicationId = 1, Dosage = "test", IsActive = true, ReminderEnabled = true,
                ReminderEmailEnabled = true, StartDate = DateTime.Now.AddDays(-1),
                ReminderTime = DateTime.Now.ToString("HH:mm")
            });
            await db.SaveChangesAsync();
        }
        using var worker = new TherapyReminderService(provider.GetRequiredService<IServiceScopeFactory>(),
            NullLogger<TherapyReminderService>.Instance);
        await worker.StartAsync(default);
        try { await sender.Sent.Task.WaitAsync(TimeSpan.FromSeconds(10)); }
        finally { await worker.StopAsync(default); }
        using var checkScope = provider.CreateScope();
        var check = checkScope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
        Assert.Equal(enabled ? 1 : 0, await check.Notifications.CountAsync());
        Assert.NotNull((await check.Therapies.SingleAsync()).ReminderLastSentDate);
    }

    private static ApplicationDbContext CreateDb() =>
        new(new DbContextOptionsBuilder<ApplicationDbContext>().UseInMemoryDatabase(Guid.NewGuid().ToString()).Options);

    private sealed class RecordingSender : IEmailSender
    {
        public bool Called { get; private set; }
        public TaskCompletionSource Sent { get; } = new(TaskCreationOptions.RunContinuationsAsynchronously);
        public Task SendEmailAsync(string to, string subject, string textBody, string htmlBody, CancellationToken cancellationToken)
        {
            Called = true;
            Sent.TrySetResult();
            return Task.CompletedTask;
        }
    }

    private sealed class TestAuthenticationHandler(
            IOptionsMonitor<AuthenticationSchemeOptions> options, ILoggerFactory logger, UrlEncoder encoder)
            : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
        {
            protected override Task<AuthenticateResult> HandleAuthenticateAsync()
            {
                if (!Request.Headers.TryGetValue("X-Test-Role", out var role))
                    return Task.FromResult(AuthenticateResult.NoResult());
                var identity = new ClaimsIdentity(new[]
                {
                    new Claim(ClaimTypes.NameIdentifier, "patient"), new Claim(ClaimTypes.Role, role.ToString())
                }, Scheme.Name);
                return Task.FromResult(AuthenticateResult.Success(new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
        }
    }
}
