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

public class DoctorControllerTests
{
    [Fact]
    public async Task ProfileRoutes_PreserveBehaviorAndRequireDoctor()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        var databaseName = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(databaseName));
        builder.Services.AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>();
        builder.Services.AddScoped<IDoctorProfileService, DoctorProfileService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(DoctorController).Assembly);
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
            db.Doctors.AddRange(
                new Doctor { Id = "doctor", UserName = "doctor", NormalizedUserName = "DOCTOR", FirstName = "Original", Email = "doctor@example.test", IsActive = false },
                new Doctor { Id = "other", UserName = "other", NormalizedUserName = "OTHER", FirstName = "Other" });
            await db.SaveChangesAsync();
        }

        const string url = "/api/Doctor/me/profile";
        var request = new DoctorProfileUpdateRequest
        {
            FirstName = " New ", LastName = " Name ", DateOfBirth = new DateTime(1985, 5, 1),
            Address = " Address ", PhoneNumber = " 061123456 ",
            Specialization = " Cardiology ", Department = " Internal medicine "
        };
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PutAsJsonAsync(url, request)).StatusCode);
        SetIdentity(client, "Patient", "doctor");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PutAsJsonAsync(url, request)).StatusCode);
        SetIdentity(client, "Doctor", null);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PutAsJsonAsync(url, request)).StatusCode);
        SetIdentity(client, "Doctor", "missing");
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync(url)).StatusCode);

        SetIdentity(client, "Doctor", "doctor");
        var before = await client.GetFromJsonAsync<DoctorProfileModel>(url);
        Assert.NotNull(before);
        Assert.Equal("Original", before.FirstName);
        Assert.Equal("doctor@example.test", before.Email);
        var invalid = await client.PutAsJsonAsync(url, new DoctorProfileUpdateRequest { LastName = "Name" });
        Assert.Equal(HttpStatusCode.BadRequest, invalid.StatusCode);

        var updated = await client.PutAsJsonAsync(url, request);
        Assert.Equal(HttpStatusCode.OK, updated.StatusCode);
        var profile = await updated.Content.ReadFromJsonAsync<DoctorProfileModel>();
        Assert.NotNull(profile);
        Assert.Equal("doctor", profile.DoctorId);
        Assert.Equal("New", profile.FirstName);
        Assert.Equal("Name", profile.LastName);
        Assert.Equal(request.DateOfBirth, profile.DateOfBirth);
        Assert.Equal("Address", profile.Address);
        Assert.Equal("061123456", profile.PhoneNumber);
        Assert.Equal("Cardiology", profile.Specialization);
        Assert.Equal("Internal medicine", profile.Department);
        Assert.Equal("doctor@example.test", profile.Email);
        var reloaded = await client.GetFromJsonAsync<DoctorProfileModel>(url);
        Assert.NotNull(reloaded);
        Assert.Equal("New", reloaded.FirstName);
        using (var scope = app.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            Assert.False((await db.Doctors.SingleAsync(d => d.Id == "doctor")).IsActive);
        }

        SetIdentity(client, "Doctor", "other");
        var other = await client.GetFromJsonAsync<DoctorProfileModel>(url);
        Assert.NotNull(other);
        Assert.Equal("Other", other.FirstName);
    }

    private static void SetIdentity(HttpClient client, string role, string? userId)
    {
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Remove("X-Test-User");
        client.DefaultRequestHeaders.Add("X-Test-Role", role);
        if (userId != null)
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

            var claims = new List<Claim> { new(ClaimTypes.Role, role.ToString()) };
            if (Request.Headers.TryGetValue("X-Test-User", out var userId))
                claims.Add(new Claim(ClaimTypes.NameIdentifier, userId.ToString()));

            var identity = new ClaimsIdentity(claims, Scheme.Name);
            return Task.FromResult(AuthenticateResult.Success(
                new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
        }
    }
}
