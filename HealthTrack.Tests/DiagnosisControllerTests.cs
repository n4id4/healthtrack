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
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace HealthTrack.Tests;

public class DiagnosisControllerTests
{
    [Fact]
    public async Task DiagnosisRoutes_RequireAuthenticationAndDoctorForStatusChanges()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        var databaseName = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(databaseName));
        builder.Services.AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>();
        builder.Services.AddScoped<IDiagnosisService, DiagnosisService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(DiagnosisController).Assembly);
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

        const string url = "/api/Diagnosis/patients/patient";
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PostAsJsonAsync(url, new DiagnosisInsertRequest())).StatusCode);
        client.DefaultRequestHeaders.Add("X-Test-Role", "Doctor");
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync("/api/Diagnosis/patients/other")).StatusCode);
        var created = await client.PostAsJsonAsync(url, new DiagnosisInsertRequest { DiagnosisName = "Test diagnosis" });
        Assert.Equal(HttpStatusCode.OK, created.StatusCode);
        var diagnoses = await client.GetFromJsonAsync<PagedResult<Application.DTOs.Models.DiagnosisModel>>(url);
        var diagnosis = Assert.Single(diagnoses!.ResultList);
        Assert.Equal("Test diagnosis", diagnosis.DiagnosisName);

        var statusUrl = $"{url}/{diagnosis.Id}/status";
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Patient");
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync("/api/Diagnosis/patients/other")).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync(url, new DiagnosisInsertRequest { DiagnosisName = "Not allowed" })).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync("/api/Diagnosis/patients/other", new DiagnosisInsertRequest { DiagnosisName = "Not allowed" })).StatusCode);
        var forbidden = await client.PatchAsJsonAsync(statusUrl, new DiagnosisStatusRequest { IsActive = false });
        Assert.Equal(HttpStatusCode.Forbidden, forbidden.StatusCode);
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Doctor");
        var updated = await client.PatchAsJsonAsync(statusUrl, new DiagnosisStatusRequest { IsActive = false });
        Assert.Equal(HttpStatusCode.OK, updated.StatusCode);
        diagnoses = await client.GetFromJsonAsync<PagedResult<Application.DTOs.Models.DiagnosisModel>>(url);
        Assert.False(Assert.Single(diagnoses!.ResultList).IsActive);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync($"{url}?pageSize=101")).StatusCode);
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Admin");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync(url, new DiagnosisInsertRequest())).StatusCode);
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
