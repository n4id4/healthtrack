using System.Net;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text.Encodings.Web;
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

public class TherapyControllerTests
{
    [Fact]
    public async Task TherapyRoutes_PreserveBehaviorAndAuthorization()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        var databaseName = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(databaseName));
        builder.Services.AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>();
        builder.Services.AddScoped<ITherapyService, TherapyService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(TherapyController).Assembly);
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
            await db.SaveChangesAsync();
        }

        const string patientUrl = "/api/Therapy/patients/patient";
        const string myUrl = "/api/Therapy/me";
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(patientUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(myUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PostAsJsonAsync(patientUrl, new TherapyInsertRequest())).StatusCode);

        client.DefaultRequestHeaders.Add("X-Test-Role", "Doctor");
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync("/api/Therapy/patients/other")).StatusCode);
        var created = await client.PostAsJsonAsync(patientUrl, new TherapyInsertRequest
        {
            TherapyName = "Medication", Dosage = "10 mg", SideEffects = "Nausea"
        });
        Assert.Equal(HttpStatusCode.OK, created.StatusCode);
        var therapies = await client.GetFromJsonAsync<PagedResult<TherapyModel>>(patientUrl);
        var therapy = Assert.Single(therapies!.ResultList);
        Assert.Equal("10 mg", therapy.Dosage);
        Assert.Equal("Nausea", therapy.SideEffects);
        var updateUrl = $"{patientUrl}/{therapy.Id}";
        var updated = await client.PutAsJsonAsync(updateUrl,
            new TherapyUpdateRequest { TherapyName = "Medication", Dosage = "20 mg", IsActive = true });
        Assert.Equal(HttpStatusCode.OK, updated.StatusCode);
        Assert.Equal("20 mg", (await updated.Content.ReadFromJsonAsync<TherapyModel>())!.Dosage);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(myUrl)).StatusCode);

        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Patient");
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync(patientUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync("/api/Therapy/patients/other")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync(patientUrl, new TherapyInsertRequest { TherapyName = "Not allowed" })).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync("/api/Therapy/patients/other", new TherapyInsertRequest { TherapyName = "Not allowed" })).StatusCode);
        var forbiddenUpdate = await client.PutAsJsonAsync(updateUrl, new TherapyUpdateRequest { TherapyName = "Medication" });
        Assert.Equal(HttpStatusCode.Forbidden, forbiddenUpdate.StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.DeleteAsync(updateUrl)).StatusCode);
        var mine = await client.GetFromJsonAsync<PagedResult<PatientTherapyModel>>(myUrl);
        Assert.Equal(therapy.Id, Assert.Single(mine!.ResultList).Id);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync($"{myUrl}?pageSize=101")).StatusCode);

        var reminderUrl = $"{myUrl}/{therapy.Id}/reminder";
        var invalidReminder = await client.PutAsJsonAsync(reminderUrl,
            new TherapyReminderRequest { Enabled = true, Time = "invalid" });
        Assert.Equal(HttpStatusCode.BadRequest, invalidReminder.StatusCode);
        var reminder = await client.PutAsJsonAsync(reminderUrl,
            new TherapyReminderRequest { Enabled = true, Time = "08:00", Title = "Reminder" });
        Assert.Equal(HttpStatusCode.OK, reminder.StatusCode);
        var taken = await client.PostAsJsonAsync($"{myUrl}/{therapy.Id}/taken", new TherapyTakenRequest { IsTaken = true });
        Assert.Equal(HttpStatusCode.OK, taken.StatusCode);
        mine = await client.GetFromJsonAsync<PagedResult<PatientTherapyModel>>(myUrl);
        var myTherapy = Assert.Single(mine!.ResultList);
        Assert.True(myTherapy.TakenToday);
        Assert.Equal("08:00", myTherapy.ReminderTime);
        Assert.Equal("Reminder", myTherapy.ReminderTitle);

        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Doctor");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PutAsJsonAsync(reminderUrl, new TherapyReminderRequest())).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync($"{myUrl}/{therapy.Id}/taken", new TherapyTakenRequest())).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.DeleteAsync(updateUrl)).StatusCode);
        therapies = await client.GetFromJsonAsync<PagedResult<TherapyModel>>(patientUrl);
        Assert.Empty(therapies!.ResultList);
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Admin");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(patientUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync(patientUrl, new TherapyInsertRequest())).StatusCode);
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
                new[] { new Claim(ClaimTypes.NameIdentifier, "patient"), new Claim(ClaimTypes.Role, role.ToString()) },
                Scheme.Name);
            return Task.FromResult(AuthenticateResult.Success(
                new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
        }
    }
}
