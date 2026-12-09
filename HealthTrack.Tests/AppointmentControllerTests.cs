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
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace HealthTrack.Tests;

public class AppointmentControllerTests
{
    [Fact]
    public async Task AppointmentRoutes_PreserveBehaviorAndAuthorization()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        var databaseName = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(databaseName));
        builder.Services.AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>();
        builder.Services.AddScoped<IAppointmentService, AppointmentService>();
        builder.Services.AddScoped<INotificationService, NotificationService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(AppointmentController).Assembly);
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
            db.Patients.Add(new Patient { Id = "patient" });
            db.Doctors.Add(new Doctor { Id = "doctor", FirstName = "Doctor" });
            await db.SaveChangesAsync();
        }

        const string patientUrl = "/api/Appointment/patients/patient";
        const string bookUrl = "/api/Appointment/book";
        const string doctorsUrl = "/api/Appointment/doctors";
        var day = DateTime.UtcNow.Date.AddDays(2);
        var date = Uri.EscapeDataString(day.ToString("O"));
        var doctorUrl = $"/api/Appointment/doctor?from={date}&to={Uri.EscapeDataString(day.AddDays(1).ToString("O"))}";
        var slotsUrl = $"/api/Appointment/free-slots?date={date}";

        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(patientUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(doctorsUrl)).StatusCode);

        client.DefaultRequestHeaders.Add("X-Test-Role", "Doctor");
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync("/api/Appointment/patients/other")).StatusCode);
        var created = await client.PostAsJsonAsync(patientUrl,
            new AppointmentInsertRequest { AppointmentDate = day.AddHours(8), AppointmentType = "Kontrola" });
        Assert.Equal(HttpStatusCode.OK, created.StatusCode);
        Assert.True((await created.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("success").GetBoolean());
        var appointments = await client.GetFromJsonAsync<PagedResult<AppointmentModel>>(patientUrl);
        var first = Assert.Single(appointments!.ResultList);
        Assert.Equal("Kontrola", first.AppointmentType);
        Assert.Single((await client.GetFromJsonAsync<PagedResult<AppointmentModel>>(doctorUrl))!.ResultList);
        var patientSlots = await client.GetFromJsonAsync<List<DateTime>>($"{patientUrl}/available-slots?date={date}");
        Assert.DoesNotContain(day.AddHours(8), patientSlots!);
        Assert.Contains(day.AddHours(9), patientSlots!);
        var doctorSlots = await client.GetFromJsonAsync<List<DateTime>>(slotsUrl);
        Assert.DoesNotContain(day.AddHours(8), doctorSlots!);
        Assert.Single((await client.GetFromJsonAsync<PagedResult<DoctorLookupModel>>(doctorsUrl))!.ResultList);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync(bookUrl,
            new AppointmentBookRequest { AppointmentDate = day.AddHours(9) })).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsJsonAsync(bookUrl,
            new AppointmentBookRequest { PatientId = "patient", AppointmentDate = day.AddHours(9) })).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.DeleteAsync($"/api/Appointment/{first.Id}")).StatusCode);
        appointments = await client.GetFromJsonAsync<PagedResult<AppointmentModel>>(patientUrl);
        Assert.Equal("Zakazano", appointments!.ResultList.Single(a => a.Id == first.Id).Status);
        Assert.Equal(HttpStatusCode.OK, (await client.DeleteAsync($"/api/Appointment/doctor/{first.Id}")).StatusCode);

        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Patient");
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync(patientUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync("/api/Appointment/patients/other")).StatusCode);
        var notifications = await client.GetFromJsonAsync<PagedResult<NotificationModel>>("/api/Notification/patient");
        var cancellation = Assert.Single(notifications!.ResultList, n => n.Title == "Doktor je otkazao termin");
        Assert.Equal("patient", cancellation.UserId);
        Assert.Contains("Doctor", cancellation.Message);
        Assert.Contains($"{day.AddHours(8):dd.MM.yyyy. HH:mm} UTC", cancellation.Message);
        Assert.False(cancellation.IsRead);
        Assert.False(cancellation.SendEmail);
        Assert.Equal(HttpStatusCode.OK, (await client.PatchAsync($"/api/Notification/patient/{cancellation.Id}/read", null)).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.DeleteAsync($"/api/Notification/patient/{cancellation.Id}")).StatusCode);
        notifications = await client.GetFromJsonAsync<PagedResult<NotificationModel>>("/api/Notification/patient");
        Assert.DoesNotContain(notifications!.ResultList, n => n.Id == cancellation.Id);
        Assert.Single((await client.GetFromJsonAsync<PagedResult<DoctorLookupModel>>(doctorsUrl))!.ResultList);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(doctorUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync($"{patientUrl}/available-slots?date={date}")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync(patientUrl, new AppointmentInsertRequest())).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync(slotsUrl)).StatusCode);
        var freeSlots = await client.GetFromJsonAsync<List<DateTime>>($"{slotsUrl}&doctorId=doctor");
        Assert.Contains(day.AddHours(8), freeSlots!);
        Assert.DoesNotContain(day.AddHours(9), freeSlots!);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync(bookUrl,
            new AppointmentBookRequest { AppointmentDate = day.AddHours(10) })).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsJsonAsync(bookUrl,
            new AppointmentBookRequest { DoctorId = "doctor", AppointmentDate = day.AddHours(10) })).StatusCode);
        appointments = await client.GetFromJsonAsync<PagedResult<AppointmentModel>>(patientUrl);
        Assert.Equal(3, appointments!.ResultList.Count);
        var patientAppointment = appointments.ResultList.Single(a => a.AppointmentDate == day.AddHours(10));
        Assert.Equal(HttpStatusCode.Forbidden, (await client.DeleteAsync($"/api/Appointment/doctor/{patientAppointment.Id}")).StatusCode);
        appointments = await client.GetFromJsonAsync<PagedResult<AppointmentModel>>(patientUrl);
        Assert.Equal("Zakazano", appointments!.ResultList.Single(a => a.Id == patientAppointment.Id).Status);
        Assert.Equal(HttpStatusCode.OK, (await client.DeleteAsync($"/api/Appointment/{patientAppointment.Id}")).StatusCode);
        appointments = await client.GetFromJsonAsync<PagedResult<AppointmentModel>>(patientUrl);
        Assert.Equal("Otkazan", appointments!.ResultList.Single(a => a.Id == patientAppointment.Id).Status);
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Admin");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(patientUrl)).StatusCode);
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

            var roleName = role.ToString();
            var userId = roleName == "Doctor" ? "doctor" : "patient";
            var identity = new ClaimsIdentity(
                new[] { new Claim(ClaimTypes.NameIdentifier, userId), new Claim(ClaimTypes.Role, roleName) },
                Scheme.Name);
            return Task.FromResult(AuthenticateResult.Success(
                new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
        }
    }
}
