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

public class PatientParameterControllerTests
{
    [Fact]
    public async Task ParameterRoutes_PreserveBehaviorAndAuthorization()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        var databaseName = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(databaseName));
        builder.Services.AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>();
        builder.Services.AddScoped<IPatientParameterService, PatientParameterService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(PatientParameterController).Assembly);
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
            db.Patients.AddRange(new Patient { Id = "patient" }, new Patient { Id = "other" });
            await db.SaveChangesAsync();
        }

        const string latest = "/api/PatientParameter/me/latest";
        const string weight = "/api/PatientParameter/me/body_weight";
        const string pressure = "/api/PatientParameter/me/blood_pressure";
        const string doctorWeight = "/api/PatientParameter/patients/patient/body_weight";
        var request = new ParameterReadingInsertRequest { Value = 70 };

        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(latest)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(weight)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(doctorWeight)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PostAsJsonAsync(weight, request)).StatusCode);

        SetIdentity(client, "Patient", "patient");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(doctorWeight)).StatusCode);
        var now = DateTime.UtcNow;
        var added = await client.PostAsJsonAsync(weight, new ParameterReadingInsertRequest
        {
            Value = 68, RecordedAt = now.AddDays(-40)
        });
        Assert.Equal(HttpStatusCode.OK, added.StatusCode);
        Assert.True((await added.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("success").GetBoolean());
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsJsonAsync(weight,
            new ParameterReadingInsertRequest { Value = 70, RecordedAt = now })).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsJsonAsync(pressure,
            new ParameterReadingInsertRequest { Value = 120, SecondaryValue = 80, RecordedAt = now })).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsJsonAsync("/api/PatientParameter/me/heart_rate",
            new ParameterReadingInsertRequest { Value = 60, RecordedAt = now.AddMinutes(-1) })).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsJsonAsync("/api/PatientParameter/me/heart_rate",
            new ParameterReadingInsertRequest { Value = 75, RecordedAt = now })).StatusCode);

        var current = await client.GetFromJsonAsync<List<PatientParameterReadingModel>>(weight);
        Assert.Equal(70, Assert.Single(current!).Value);
        var all = await client.GetFromJsonAsync<List<PatientParameterReadingModel>>($"{weight}?period=all");
        Assert.Equal(new decimal[] { 68, 70 }, all!.Select(x => x.Value));
        var readings = await client.GetFromJsonAsync<List<PatientParameterReadingModel>>($"{pressure}?period=all");
        Assert.Contains(readings!, x => x.ParameterKey == "blood_pressure_systolic" && x.Value == 120);
        Assert.Contains(readings!, x => x.ParameterKey == "blood_pressure_diastolic" && x.Value == 80);
        var latestReadings = await client.GetFromJsonAsync<List<PatientParameterReadingModel>>(latest);
        Assert.NotNull(latestReadings);
        Assert.Equal(70, latestReadings.Single(x => x.ParameterKey == "body_weight").Value);
        var hrv = Assert.Single((await client.GetFromJsonAsync<List<PatientParameterReadingModel>>(
            "/api/PatientParameter/me/heart_rate_variability"))!);
        Assert.Equal(200, hrv.Value);
        Assert.Equal(hrv.Value, latestReadings.Single(x => x.ParameterKey == "heart_rate_variability").Value);

        SetIdentity(client, "Patient", "other");
        Assert.Empty((await client.GetFromJsonAsync<List<PatientParameterReadingModel>>(latest))!);
        Assert.Empty((await client.GetFromJsonAsync<List<PatientParameterReadingModel>>($"{weight}?period=all"))!);
        SetIdentity(client, "Doctor", "doctor");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(latest)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(weight)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync(weight, request)).StatusCode);
        var doctorWeek = await client.GetFromJsonAsync<List<PatientParameterReadingModel>>(doctorWeight);
        Assert.Equal(70, Assert.Single(doctorWeek!).Value);
        var doctorAll = await client.GetFromJsonAsync<List<PatientParameterReadingModel>>($"{doctorWeight}?period=all");
        Assert.Equal(new decimal[] { 68, 70 }, doctorAll!.Select(x => x.Value));
        var doctorHrv = Assert.Single((await client.GetFromJsonAsync<List<PatientParameterReadingModel>>(
            "/api/PatientParameter/patients/patient/heart_rate_variability"))!);
        Assert.Equal(hrv.Value, doctorHrv.Value);

        SetIdentity(client, "Patient", "patient");
        all = await client.GetFromJsonAsync<List<PatientParameterReadingModel>>($"{weight}?period=all");
        Assert.Equal(new decimal[] { 68, 70 }, all!.Select(x => x.Value));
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
