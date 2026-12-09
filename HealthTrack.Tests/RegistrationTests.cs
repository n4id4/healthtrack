using System.IdentityModel.Tokens.Jwt;
using System.Net;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text.Encodings.Web;
using API.Controllers;
using API.Services;
using Application.DTOs;
using Application.DTOs.Models;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;

namespace HealthTrack.Tests;

public class RegistrationTests
{
    [Fact]
    public async Task PublicRegistration_OnlyCreatesPatients_AndAdminCanCreateDoctors()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        builder.Configuration.AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["JwtSettings:SecretKey"] = "test-key-not-for-production-123456789",
            ["JwtSettings:Issuer"] = "test",
            ["JwtSettings:Audience"] = "test",
            ["JwtSettings:ExpirationMinutes"] = "60"
        });
        var databaseName = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(databaseName)
                .ConfigureWarnings(warnings => warnings.Ignore(InMemoryEventId.TransactionIgnoredWarning)));
        builder.Services.AddIdentity<User, IdentityRole>(options =>
            options.Password.RequireNonAlphanumeric = false)
            .AddEntityFrameworkStores<ApplicationDbContext>().AddDefaultTokenProviders();
        builder.Services.AddAuthentication(options =>
            {
                options.DefaultAuthenticateScheme = "Test";
                options.DefaultChallengeScheme = "Test";
                options.DefaultForbidScheme = "Test";
            })
            .AddScheme<AuthenticationSchemeOptions, TestAuthenticationHandler>("Test", _ => { });
        builder.Services.AddAuthorization();
        builder.Services.AddSingleton<IEmailSender, FakeSender>();
        builder.Services.AddScoped<TokenRevocationService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(AuthController).Assembly);
        await using var app = builder.Build();
        app.UseAuthentication();
        app.UseAuthorization();
        app.MapControllers();
        await app.StartAsync();
        using var scope = app.Services.CreateScope();
        var roles = scope.ServiceProvider.GetRequiredService<RoleManager<IdentityRole>>();
        Assert.True((await roles.CreateAsync(new IdentityRole("Doctor"))).Succeeded);
        var users = scope.ServiceProvider.GetRequiredService<UserManager<User>>();
        var address = app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>()!;
        using var client = new HttpClient { BaseAddress = new Uri(Assert.Single(address.Addresses)) };
        var payload = new Dictionary<string, object>
        {
            ["email"] = "patient@example.com", ["password"] = "Test123",
            ["firstName"] = "Test", ["lastName"] = "Patient", ["dateOfBirth"] = "1990-01-01"
        };

        foreach (var (attemptedField, attemptedValue) in new (string, object)[]
                 { ("role", "Doctor"), ("role", "Admin"), ("Role", "Doctor"), ("isAdmin", true) })
        {
            payload[attemptedField] = attemptedValue;
            Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync("/api/Auth/register", payload)).StatusCode);
            Assert.Null(await users.FindByEmailAsync("patient@example.com"));
            payload.Remove(attemptedField);
        }

        payload.Remove("dateOfBirth");
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync("/api/Auth/register", payload)).StatusCode);
        payload["dateOfBirth"] = "1990-01-01";
        var response = await client.PostAsJsonAsync("/api/Auth/register", payload);
        Assert.Equal(HttpStatusCode.OK, response.StatusCode);
        var json = await response.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>();
        Assert.Equal("Patient", json.GetProperty("role").GetString());
        var token = json.GetProperty("token").GetString()!;
        using var jwtPayload = System.Text.Json.JsonDocument.Parse(
            Microsoft.IdentityModel.Tokens.Base64UrlEncoder.DecodeBytes(token.Split('.')[1]));
        Assert.Equal("Patient", jwtPayload.RootElement.GetProperty(ClaimTypes.Role).GetString());
        var patient = await users.FindByEmailAsync("patient@example.com");
        Assert.IsType<Patient>(patient);
        Assert.Equal(new[] { "Patient" }, await users.GetRolesAsync(patient!));
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync("/api/Auth/register", payload)).StatusCode);

        payload["email"] = "doctor@example.com";
        payload["role"] = "Doctor";
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PostAsJsonAsync("/api/Admin/users", payload)).StatusCode);
        client.DefaultRequestHeaders.Add("X-Test-Role", "Patient");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync("/api/Admin/users", payload)).StatusCode);
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Admin");
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsJsonAsync("/api/Admin/users", payload)).StatusCode);
        var doctor = await users.FindByEmailAsync("doctor@example.com");
        Assert.IsType<Doctor>(doctor);
        Assert.Contains("Doctor", await users.GetRolesAsync(doctor!));
        var doctorPage = await client.GetFromJsonAsync<PagedResult<AdminUserModel>>("/api/Admin/users?role=Doctor&pageSize=1");
        Assert.Equal(1, doctorPage!.TotalCount);
        Assert.Equal("doctor@example.com", Assert.Single(doctorPage.ResultList).Email);
        var nextPage = await client.GetFromJsonAsync<PagedResult<AdminUserModel>>("/api/Admin/users?role=Doctor&page=1&pageSize=1");
        Assert.Equal(1, nextPage!.TotalCount);
        Assert.Empty(nextPage.ResultList);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync("/api/Admin/users?pageSize=101")).StatusCode);
    }

    private sealed class FakeSender : IEmailSender
    {
        public Task SendEmailAsync(string to, string subject, string textBody, string htmlBody,
            CancellationToken cancellationToken) => Task.CompletedTask;
    }

    private sealed class TestAuthenticationHandler(
        IOptionsMonitor<AuthenticationSchemeOptions> options, ILoggerFactory logger, UrlEncoder encoder)
        : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
    {
        protected override Task<AuthenticateResult> HandleAuthenticateAsync()
        {
            if (!Request.Headers.TryGetValue("X-Test-Role", out var role))
                return Task.FromResult(AuthenticateResult.NoResult());
            var identity = new ClaimsIdentity(
                new[] { new Claim(ClaimTypes.NameIdentifier, "test"), new Claim(ClaimTypes.Role, role.ToString()) },
                Scheme.Name);
            return Task.FromResult(AuthenticateResult.Success(
                new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
        }
    }
}
