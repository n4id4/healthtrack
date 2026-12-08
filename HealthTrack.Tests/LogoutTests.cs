using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Security.Claims;
using System.IdentityModel.Tokens.Jwt;
using System.Text.RegularExpressions;
using API.Controllers;
using API.Services;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.IdentityModel.Tokens;

namespace HealthTrack.Tests;

public class LogoutTests
{
    [Fact]
    public async Task LogoutRemovesOnlyExpiredRevocationsForCurrentUser()
    {
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        await using var db = new ApplicationDbContext(options);
        var now = DateTimeOffset.UtcNow.ToUnixTimeSeconds();
        var expiredId = Guid.NewGuid().ToString();
        var activeId = Guid.NewGuid().ToString();
        var newId = Guid.NewGuid().ToString();
        db.Set<IdentityUserToken<string>>().AddRange(
            new IdentityUserToken<string> { UserId = "user", LoginProvider = "HealthTrackRevokedJwt", Name = expiredId, Value = (now - 10).ToString() },
            new IdentityUserToken<string> { UserId = "user", LoginProvider = "HealthTrackRevokedJwt", Name = activeId, Value = (now + 600).ToString() },
            new IdentityUserToken<string> { UserId = "user", LoginProvider = "OtherProvider", Name = "other", Value = "other" },
            new IdentityUserToken<string> { UserId = "other", LoginProvider = "HealthTrackRevokedJwt", Name = expiredId, Value = (now - 10).ToString() });
        await db.SaveChangesAsync();
        var principal = new ClaimsPrincipal(new ClaimsIdentity(new[]
        {
            new Claim(ClaimTypes.NameIdentifier, "user"), new Claim(JwtRegisteredClaimNames.Jti, newId),
            new Claim(JwtRegisteredClaimNames.Exp, (now + 600).ToString())
        }));
        var service = new TokenRevocationService(db, Microsoft.Extensions.Logging.Abstractions.NullLogger<TokenRevocationService>.Instance);
        Assert.True(await service.RevokeAsync(principal, CancellationToken.None));
        var tokens = await db.Set<IdentityUserToken<string>>().ToListAsync();
        Assert.DoesNotContain(tokens, token => token.UserId == "user" && token.Name == expiredId);
        Assert.Contains(tokens, token => token.UserId == "user" && token.Name == activeId);
        Assert.Contains(tokens, token => token.UserId == "user" && token.Name == newId);
        Assert.Contains(tokens, token => token.UserId == "user" && token.LoginProvider == "OtherProvider");
        Assert.Contains(tokens, token => token.UserId == "other" && token.Name == expiredId);
    }

    [Fact]
    public async Task LogoutRevokesOnlyCurrentTokenAndPersistsAcrossScopes()
    {
        const string key = "test-key-not-for-production-123456789";
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        builder.Configuration.AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["JwtSettings:SecretKey"] = key, ["JwtSettings:Issuer"] = "test",
            ["JwtSettings:Audience"] = "test", ["JwtSettings:ExpirationMinutes"] = "60"
        });
        var dbName = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(dbName)
                .ConfigureWarnings(warnings => warnings.Ignore(InMemoryEventId.TransactionIgnoredWarning)));
        builder.Services.AddIdentity<User, IdentityRole>(options => options.Password.RequireNonAlphanumeric = false)
            .AddEntityFrameworkStores<ApplicationDbContext>().AddDefaultTokenProviders();
        builder.Services.AddScoped<TokenRevocationService>();
        var sender = new FakeSender();
        builder.Services.AddSingleton<IEmailSender>(sender);
        builder.Services.AddAuthentication(options =>
            {
                options.DefaultAuthenticateScheme = JwtBearerDefaults.AuthenticationScheme;
                options.DefaultChallengeScheme = JwtBearerDefaults.AuthenticationScheme;
            })
            .AddJwtBearer(options =>
            {
                options.TokenValidationParameters = new TokenValidationParameters
                {
                    ValidateIssuer = true, ValidIssuer = "test", ValidateAudience = true, ValidAudience = "test",
                    ValidateLifetime = true, ClockSkew = TimeSpan.Zero, ValidateIssuerSigningKey = true,
                    IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(key))
                };
                options.Events = new JwtBearerEvents
                {
                    OnTokenValidated = context => context.HttpContext.RequestServices
                        .GetRequiredService<TokenRevocationService>().ValidateAsync(context)
                };
            });
        builder.Services.AddAuthorization();
        builder.Services.AddControllers().AddApplicationPart(typeof(AuthController).Assembly);
        await using var app = builder.Build();
        app.UseAuthentication();
        app.UseAuthorization();
        app.MapControllers();
        await app.StartAsync();
        var addresses = app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>()!;
        using var client = new HttpClient { BaseAddress = new Uri(Assert.Single(addresses.Addresses)) };
        var registration = await client.PostAsJsonAsync("/api/Auth/register", new
        {
            email = "test@example.com", password = "Test123", firstName = "Test", lastName = "User",
            dateOfBirth = "1990-01-01"
        });
        Assert.Equal(HttpStatusCode.OK, registration.StatusCode);
        var registrationBody = await registration.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>();
        var patientId = registrationBody.GetProperty("userId").GetString()!;
        var firstToken = registrationBody.GetProperty("token").GetString();
        var login = await client.PostAsJsonAsync("/api/Auth/login", new { email = "test@example.com", password = "Test123" });
        Assert.Equal(HttpStatusCode.OK, login.StatusCode);
        var secondToken = (await login.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>())
            .GetProperty("token").GetString();
        Assert.NotEqual(firstToken, secondToken);

        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", firstToken);
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync("/api/Auth/me")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsync("/api/Auth/logout", null)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync("/api/Auth/me")).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PostAsync("/api/Auth/logout", null)).StatusCode);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", secondToken);
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync("/api/Auth/me")).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsync("/api/Auth/logout", null)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync("/api/Auth/me")).StatusCode);

        async Task<string> SignIn(string password)
        {
            var result = await client.PostAsJsonAsync("/api/Auth/login", new { email = "test@example.com", password });
            Assert.Equal(HttpStatusCode.OK, result.StatusCode);
            return (await result.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>()).GetProperty("token").GetString()!;
        }

        async Task CheckToken(string token, HttpStatusCode expected)
        {
            client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", token);
            Assert.Equal(expected, (await client.GetAsync("/api/Auth/me")).StatusCode);
        }

        firstToken = await SignIn("Test123");
        secondToken = await SignIn("Test123");
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", firstToken);
        var invalidChange = await client.PostAsJsonAsync("/api/Auth/change-password",
            new { currentPassword = "Wrong123", newPassword = "Next123" });
        Assert.Equal(HttpStatusCode.BadRequest, invalidChange.StatusCode);
        await CheckToken(secondToken, HttpStatusCode.OK);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", firstToken);
        var changed = await client.PostAsJsonAsync("/api/Auth/change-password",
            new { currentPassword = "Test123", newPassword = "Next123" });
        Assert.Equal(HttpStatusCode.OK, changed.StatusCode);
        await CheckToken(firstToken, HttpStatusCode.Unauthorized);
        await CheckToken(secondToken, HttpStatusCode.Unauthorized);
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.PostAsJsonAsync("/api/Auth/login",
            new { email = "test@example.com", password = "Test123" })).StatusCode);
        firstToken = await SignIn("Next123");
        secondToken = await SignIn("Next123");
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", firstToken);
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsync("/api/Auth/change-password/request-code", null)).StatusCode);
        var code = Assert.Single(Regex.Matches(sender.LastText, @"\b\d{8}\b").Cast<Match>()).Value;
        var wrongCode = code == "00000000" ? "00000001" : "00000000";
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync("/api/Auth/change-password/confirm",
            new { code = wrongCode, newPassword = "Third123" })).StatusCode);
        await CheckToken(secondToken, HttpStatusCode.OK);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", firstToken);
        var confirmed = await client.PostAsJsonAsync("/api/Auth/change-password/confirm",
            new { code, newPassword = "Third123" });
        Assert.Equal(HttpStatusCode.OK, confirmed.StatusCode);
        await CheckToken(firstToken, HttpStatusCode.Unauthorized);
        await CheckToken(secondToken, HttpStatusCode.Unauthorized);
        firstToken = await SignIn("Third123");
        secondToken = await SignIn("Third123");
        client.DefaultRequestHeaders.Authorization = null;
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsJsonAsync("/api/Auth/forgot-password",
            new { email = "test@example.com" })).StatusCode);
        code = Assert.Single(Regex.Matches(sender.LastText, @"\b\d{8}\b").Cast<Match>()).Value;
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsJsonAsync("/api/Auth/reset-password",
            new { email = "test@example.com", code, newPassword = "Fourth123" })).StatusCode);
        await CheckToken(firstToken, HttpStatusCode.Unauthorized);
        await CheckToken(secondToken, HttpStatusCode.Unauthorized);
        var freshToken = await SignIn("Fourth123");
        await CheckToken(freshToken, HttpStatusCode.OK);
        using (var scope = app.Services.CreateScope())
        {
            var roles = scope.ServiceProvider.GetRequiredService<RoleManager<IdentityRole>>();
            var users = scope.ServiceProvider.GetRequiredService<UserManager<User>>();
            Assert.True((await roles.CreateAsync(new IdentityRole("Admin"))).Succeeded);
            var admin = new User { UserName = "admin@example.com", Email = "admin@example.com", FirstName = "Admin", LastName = "Test" };
            Assert.True((await users.CreateAsync(admin, "Admin123")).Succeeded);
            Assert.True((await users.AddToRoleAsync(admin, "Admin")).Succeeded);
        }
        client.DefaultRequestHeaders.Authorization = null;
        var adminLogin = await client.PostAsJsonAsync("/api/Auth/login", new { email = "admin@example.com", password = "Admin123" });
        Assert.Equal(HttpStatusCode.OK, adminLogin.StatusCode);
        var adminToken = (await adminLogin.Content.ReadFromJsonAsync<System.Text.Json.JsonElement>()).GetProperty("token").GetString();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", adminToken);
        Assert.Equal(HttpStatusCode.OK, (await client.PutAsJsonAsync($"/api/Admin/users/{patientId}",
            new { firstName = "Test", lastName = "User", dateOfBirth = "1990-01-01", isActive = true, newPassword = "Fifth123" })).StatusCode);
        await CheckToken(freshToken, HttpStatusCode.Unauthorized);
        await CheckToken(adminToken!, HttpStatusCode.OK);
        await CheckToken(await SignIn("Fifth123"), HttpStatusCode.OK);
    }

    private sealed class FakeSender : IEmailSender
    {
        public string LastText { get; private set; } = string.Empty;
        public Task SendEmailAsync(string to, string subject, string textBody, string htmlBody,
            CancellationToken cancellationToken)
        {
            LastText = textBody;
            return Task.CompletedTask;
        }
    }
}
