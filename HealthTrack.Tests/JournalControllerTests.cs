using System.Net;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text.Encodings.Web;
using System.Text.Json;
using API.Controllers;
using Application.DTOs;
using Application.DTOs.Models;
using Application.Services.Patient;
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

public class JournalControllerTests
{
    [Fact]
    public async Task JournalRoutes_PreserveBehaviorAndIsolateOwners()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        var databaseName = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(databaseName));
        builder.Services.AddScoped<IJournalService, JournalService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(JournalController).Assembly);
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
        const string url = "/api/Journal/me";
        var today = DateTime.Today;
        var dayUrl = $"{url}?date={Uri.EscapeDataString(today.ToString("yyyy-MM-dd"))}";
        var request = new JournalEntryInsertRequest
        {
            Category = "nutrition", Content = " Patient entry ", EntryDate = today.AddHours(12)
        };

        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PostAsJsonAsync(url, request)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.DeleteAsync($"{url}/1")).StatusCode);

        SetIdentity(client, "Admin", "admin");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync(url, request)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.DeleteAsync($"{url}/1")).StatusCode);

        SetIdentity(client, "Patient", "patient");
        var patientResponse = await client.PostAsJsonAsync(url, request);
        Assert.Equal(HttpStatusCode.OK, patientResponse.StatusCode);
        var patientEntry = (await patientResponse.Content.ReadFromJsonAsync<JournalEntryModel>())!;
        Assert.Equal("Nutrition", patientEntry.Category);
        Assert.Equal("Patient entry", patientEntry.Content);
        Assert.Equal(patientEntry.Id, Assert.Single((await client.GetFromJsonAsync<PagedResult<JournalEntryModel>>(dayUrl))!.ResultList).Id);
        Assert.Single((await client.GetFromJsonAsync<PagedResult<JournalEntryModel>>(url))!.ResultList);
        var otherDayUrl = $"{url}?date={today.AddDays(-1):yyyy-MM-dd}";
        Assert.Empty((await client.GetFromJsonAsync<PagedResult<JournalEntryModel>>(otherDayUrl))!.ResultList);

        SetIdentity(client, "Patient", "another-patient");
        Assert.Empty((await client.GetFromJsonAsync<PagedResult<JournalEntryModel>>(dayUrl))!.ResultList);
        Assert.Equal(HttpStatusCode.InternalServerError, (await client.DeleteAsync($"{url}/{patientEntry.Id}")).StatusCode);

        SetIdentity(client, "Doctor", "doctor");
        Assert.Empty((await client.GetFromJsonAsync<PagedResult<JournalEntryModel>>(dayUrl))!.ResultList);
        var doctorResponse = await client.PostAsJsonAsync(url, new JournalEntryInsertRequest
        {
            Category = "Gratitude", Content = "Doctor entry", EntryDate = today.AddHours(13)
        });
        Assert.Equal(HttpStatusCode.OK, doctorResponse.StatusCode);
        var doctorEntry = (await doctorResponse.Content.ReadFromJsonAsync<JournalEntryModel>())!;
        Assert.Equal(doctorEntry.Id, Assert.Single((await client.GetFromJsonAsync<PagedResult<JournalEntryModel>>(dayUrl))!.ResultList).Id);
        Assert.Equal(HttpStatusCode.InternalServerError, (await client.DeleteAsync($"{url}/{patientEntry.Id}")).StatusCode);

        SetIdentity(client, "Patient", "patient");
        Assert.Equal(HttpStatusCode.InternalServerError, (await client.DeleteAsync($"{url}/{doctorEntry.Id}")).StatusCode);
        Assert.Equal(patientEntry.Id, Assert.Single((await client.GetFromJsonAsync<PagedResult<JournalEntryModel>>(dayUrl))!.ResultList).Id);
        var deleted = await client.DeleteAsync($"{url}/{patientEntry.Id}");
        Assert.Equal(HttpStatusCode.OK, deleted.StatusCode);
        Assert.True((await deleted.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("success").GetBoolean());
        Assert.Empty((await client.GetFromJsonAsync<PagedResult<JournalEntryModel>>(dayUrl))!.ResultList);

        SetIdentity(client, "Doctor", "doctor");
        Assert.Equal(doctorEntry.Id, Assert.Single((await client.GetFromJsonAsync<PagedResult<JournalEntryModel>>(dayUrl))!.ResultList).Id);
        Assert.Equal(HttpStatusCode.OK, (await client.DeleteAsync($"{url}/{doctorEntry.Id}")).StatusCode);
        Assert.Empty((await client.GetFromJsonAsync<PagedResult<JournalEntryModel>>(dayUrl))!.ResultList);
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
