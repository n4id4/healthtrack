using System.Net;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text.Encodings.Web;
using API.Controllers;
using Application.DTOs;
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

public class AppointmentAnalyticsTests
{
    [Fact]
    public async Task Endpoint_RestrictsRoleAndDoctorAndPreservesCancelledAndBoundaries()
    {
        var dbName = Guid.NewGuid().ToString();
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        builder.Services.AddDbContext<ApplicationDbContext>(o => o.UseInMemoryDatabase(dbName));
        builder.Services.AddScoped<IAppointmentAnalyticsService, AppointmentAnalyticsService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(AppointmentAnalyticsController).Assembly);
        builder.Services.AddAuthentication("Test").AddScheme<AuthenticationSchemeOptions, Handler>("Test", _ => { });
        builder.Services.AddAuthorization();
        await using var app = builder.Build();
        app.UseAuthentication();
        app.UseAuthorization();
        app.MapControllers();
        await app.StartAsync();
        using (var scope = app.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            db.Doctors.AddRange(new Doctor { Id = "doctor", Department = "Kardiologija" }, new Doctor { Id = "other", Department = "Drugi" });
            db.Appointments.AddRange(
                new Appointment { DoctorId = "doctor", Status = "Zakazano", AppointmentDate = new DateTime(2026, 1, 1, 0, 0, 0, DateTimeKind.Utc) },
                new Appointment { DoctorId = "doctor", Status = "Otkazan", AppointmentDate = new DateTime(2026, 1, 2, 0, 0, 0, DateTimeKind.Utc) },
                new Appointment { DoctorId = "doctor", Status = "Obavljeno", AppointmentDate = new DateTime(2026, 1, 3, 0, 0, 0, DateTimeKind.Utc) },
                new Appointment { DoctorId = "other", Status = "Zakazano", AppointmentDate = new DateTime(2026, 1, 1, 12, 0, 0, DateTimeKind.Utc) });
            await db.SaveChangesAsync();
        }
        var addresses = app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>()!;
        using var client = new HttpClient { BaseAddress = new Uri(Assert.Single(addresses.Addresses)) };
        const string url = "/api/appointment-analytics?from=2026-01-01T00%3A00%3A00Z&to=2026-01-03T00%3A00%3A00Z";
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(url)).StatusCode);
        client.DefaultRequestHeaders.Add("X-Role", "Patient");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(url)).StatusCode);
        client.DefaultRequestHeaders.Remove("X-Role");
        client.DefaultRequestHeaders.Add("X-Role", "Doctor");
        var result = await client.GetFromJsonAsync<AppointmentAnalyticsResponse>(url);
        Assert.NotNull(result);
        Assert.Equal("Kardiologija", result.Department);
        Assert.Equal(new[] { "Zakazano", "Otkazan" }, result.Appointments.Select(a => a.Status));
        Assert.Equal(TimeSpan.Zero, result.Appointments[0].AppointmentDate.Offset);
        var shifted = await client.GetFromJsonAsync<AppointmentAnalyticsResponse>(
            "/api/appointment-analytics?from=2026-01-01T01%3A00%3A00%2B01%3A00&to=2026-01-03T01%3A00%3A00%2B01%3A00");
        Assert.Equal(2, shifted!.Appointments.Count);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync("/api/appointment-analytics")).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync("/api/appointment-analytics?from=2026-01-02T00%3A00%3A00Z&to=2026-01-01T00%3A00%3A00Z")).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync("/api/appointment-analytics?from=2025-01-01T00%3A00%3A00Z&to=2027-01-01T00%3A00%3A00Z")).StatusCode);
        client.DefaultRequestHeaders.Add("X-User", "missing");
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync(url)).StatusCode);
    }

    private sealed class Handler(IOptionsMonitor<AuthenticationSchemeOptions> options, ILoggerFactory logger, UrlEncoder encoder)
        : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
    {
        protected override Task<AuthenticateResult> HandleAuthenticateAsync()
        {
            if (!Request.Headers.TryGetValue("X-Role", out var role))
                return Task.FromResult(AuthenticateResult.NoResult());
            var identity = new ClaimsIdentity(new[] {
                new Claim(ClaimTypes.NameIdentifier, Request.Headers["X-User"].FirstOrDefault() ?? "doctor"),
                new Claim(ClaimTypes.Role, role.ToString())
            }, Scheme.Name);
            return Task.FromResult(AuthenticateResult.Success(new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
        }
    }
}
