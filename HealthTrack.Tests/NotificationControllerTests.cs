using System.Net;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text.Encodings.Web;
using System.Text.Json;
using API.Controllers;
using Application.DTOs;
using Application.DTOs.Models;
using Application.Services.Patient;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace HealthTrack.Tests;

public class NotificationControllerTests
{
    [Fact]
    public async Task NotificationRoutes_PreserveBehaviorAndIsolateOwners()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        var databaseName = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(databaseName));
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
        var addresses = app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>()!;
        using var client = new HttpClient { BaseAddress = new Uri(Assert.Single(addresses.Addresses)) };
        using (var scope = app.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            db.Patients.Add(new Patient { Id = "patient", FirstName = "Patient" });
            db.Doctors.Add(new Doctor { Id = "doctor", FirstName = "Doctor" });
            db.Appointments.Add(new Appointment
            {
                PatientId = "patient", DoctorId = "doctor", AppointmentDate = DateTime.UtcNow.AddDays(1),
                AppointmentType = "Kontrola", Status = "Zakazano"
            });
            await db.SaveChangesAsync();
        }

        const string doctorUrl = "/api/Notification/doctor";
        const string patientUrl = "/api/Notification/patient";
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(doctorUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PatchAsync($"{doctorUrl}/1/read", null)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(patientUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PatchAsync($"{patientUrl}/1/read", null)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.DeleteAsync($"{patientUrl}/1")).StatusCode);

        SetIdentity(client, "Doctor", "doctor");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(patientUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PatchAsync($"{patientUrl}/1/read", null)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.DeleteAsync($"{patientUrl}/1")).StatusCode);
        var doctorNotifications = await client.GetFromJsonAsync<PagedResult<NotificationModel>>($"{doctorUrl}?pageSize=1");
        var doctorNotification = Assert.Single(doctorNotifications!.ResultList);
        Assert.Equal("doctor", doctorNotification.UserId);
        Assert.Contains("Patient", doctorNotification.Message);
        Assert.False(doctorNotification.IsRead);
        Assert.Single((await client.GetFromJsonAsync<PagedResult<NotificationModel>>(doctorUrl))!.ResultList);

        SetIdentity(client, "Patient", "patient");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(doctorUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PatchAsync($"{doctorUrl}/{doctorNotification.Id}/read", null)).StatusCode);
        var patientNotifications = await client.GetFromJsonAsync<PagedResult<NotificationModel>>($"{patientUrl}?pageSize=1");
        var patientNotification = Assert.Single(patientNotifications!.ResultList);
        Assert.Equal("patient", patientNotification.UserId);
        Assert.Contains("Doctor", patientNotification.Message);
        Assert.False(patientNotification.IsRead);
        Assert.Single((await client.GetFromJsonAsync<PagedResult<NotificationModel>>(patientUrl))!.ResultList);
        Assert.Equal(HttpStatusCode.InternalServerError, (await client.PatchAsync($"{patientUrl}/{doctorNotification.Id}/read", null)).StatusCode);
        Assert.Equal(HttpStatusCode.InternalServerError, (await client.DeleteAsync($"{patientUrl}/{doctorNotification.Id}")).StatusCode);

        SetIdentity(client, "Patient", "other-patient");
        Assert.Empty((await client.GetFromJsonAsync<PagedResult<NotificationModel>>(patientUrl))!.ResultList);
        Assert.Equal(HttpStatusCode.InternalServerError, (await client.PatchAsync($"{patientUrl}/{patientNotification.Id}/read", null)).StatusCode);
        Assert.Equal(HttpStatusCode.InternalServerError, (await client.DeleteAsync($"{patientUrl}/{patientNotification.Id}")).StatusCode);

        SetIdentity(client, "Doctor", "other-doctor");
        Assert.Empty((await client.GetFromJsonAsync<PagedResult<NotificationModel>>(doctorUrl))!.ResultList);
        Assert.Equal(HttpStatusCode.InternalServerError, (await client.PatchAsync($"{doctorUrl}/{doctorNotification.Id}/read", null)).StatusCode);
        SetIdentity(client, "Doctor", "doctor");
        Assert.Equal(HttpStatusCode.InternalServerError, (await client.PatchAsync($"{doctorUrl}/{patientNotification.Id}/read", null)).StatusCode);
        doctorNotifications = await client.GetFromJsonAsync<PagedResult<NotificationModel>>(doctorUrl);
        Assert.False(Assert.Single(doctorNotifications!.ResultList).IsRead);
        var doctorRead = await client.PatchAsync($"{doctorUrl}/{doctorNotification.Id}/read", null);
        Assert.Equal(HttpStatusCode.OK, doctorRead.StatusCode);
        Assert.True((await doctorRead.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("success").GetBoolean());
        var readDoctorNotification = Assert.Single((await client.GetFromJsonAsync<PagedResult<NotificationModel>>(doctorUrl))!.ResultList);
        Assert.True(readDoctorNotification.IsRead);
        Assert.NotNull(readDoctorNotification.ReadAt);

        SetIdentity(client, "Patient", "patient");
        patientNotifications = await client.GetFromJsonAsync<PagedResult<NotificationModel>>(patientUrl);
        Assert.False(Assert.Single(patientNotifications!.ResultList).IsRead);
        var patientRead = await client.PatchAsync($"{patientUrl}/{patientNotification.Id}/read", null);
        Assert.Equal(HttpStatusCode.OK, patientRead.StatusCode);
        Assert.True((await patientRead.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("success").GetBoolean());
        var readPatientNotification = Assert.Single((await client.GetFromJsonAsync<PagedResult<NotificationModel>>(patientUrl))!.ResultList);
        Assert.True(readPatientNotification.IsRead);
        Assert.NotNull(readPatientNotification.ReadAt);
        var dismissed = await client.DeleteAsync($"{patientUrl}/{patientNotification.Id}");
        Assert.Equal(HttpStatusCode.OK, dismissed.StatusCode);
        Assert.True((await dismissed.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("success").GetBoolean());
        Assert.Empty((await client.GetFromJsonAsync<PagedResult<NotificationModel>>(patientUrl))!.ResultList);
        Assert.Empty((await client.GetFromJsonAsync<PagedResult<NotificationModel>>(patientUrl))!.ResultList);

        SetIdentity(client, "Doctor", "doctor");
        Assert.True(Assert.Single((await client.GetFromJsonAsync<PagedResult<NotificationModel>>(doctorUrl))!.ResultList).IsRead);
    }

    private static void SetIdentity(HttpClient client, string role, string userId)
    {
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Remove("X-Test-User");
        client.DefaultRequestHeaders.Add("X-Test-Role", role);
        client.DefaultRequestHeaders.Add("X-Test-User", userId);
    }

    private sealed class TestAuthenticationHandler(
        IOptionsMonitor<AuthenticationSchemeOptions> options,
        ILoggerFactory logger,
        UrlEncoder encoder) : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
    {
        protected override Task<AuthenticateResult> HandleAuthenticateAsync()
        {
            if (!Request.Headers.TryGetValue("X-Test-Role", out var role))
                return Task.FromResult(AuthenticateResult.NoResult());

            var identity = new ClaimsIdentity(
                new[]
                {
                    new Claim(ClaimTypes.NameIdentifier, Request.Headers["X-Test-User"].ToString()),
                    new Claim(ClaimTypes.Role, role.ToString())
                },
                Scheme.Name);
            return Task.FromResult(AuthenticateResult.Success(
                new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
        }
    }
}
