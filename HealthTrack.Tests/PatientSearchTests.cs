using System.Net;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text.Encodings.Web;
using API.Controllers;
using Application.DTOs;
using Application.DTOs.Models;
using Application.SearchObjects;
using Application.Services.Patient;
using AutoMapper;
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

public class PatientSearchTests
{
    [Fact]
    public void PatientSearchAndPaging_TranslateToSqlServer()
    {
        var services = new ServiceCollection();
        services.AddLogging();
        services.AddDbContext<ApplicationDbContext>(options =>
            options.UseSqlServer("Server=localhost;Database=TranslationOnly;User Id=unused;Password=unused;TrustServerCertificate=True"));
        services.AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>();
        services.AddAutoMapper(cfg => cfg.AddProfile<Application.Mappings.MappingProfile>());
        using var provider = services.BuildServiceProvider();
        using var scope = provider.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
        var service = new SearchablePatientService(
            db, scope.ServiceProvider.GetRequiredService<IMapper>(), scope.ServiceProvider.GetRequiredService<UserManager<User>>());
        var query = service.AddFilter(
            new PatientSearchObject { NameGTE = "Ana", LastNameGTE = "Bosic" },
            db.Patients);
        var sql = service.Order(query).Skip(1).Take(1).ToQueryString();
        Assert.Contains("ORDER BY", sql);
        Assert.Contains("OFFSET", sql);
        Assert.Contains("WHERE", sql);
    }

    [Fact]
    public async Task PatientList_FiltersBeforeCountingAndPaging_AndValidatesParameters()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        var databaseName = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(databaseName));
        builder.Services.AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>();
        builder.Services.AddAutoMapper(cfg => cfg.AddProfile<Application.Mappings.MappingProfile>());
        builder.Services.AddScoped<IPatientService, PatientService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(PatientController).Assembly);
        builder.Services.AddAuthentication("Test")
            .AddScheme<AuthenticationSchemeOptions, DoctorAuthenticationHandler>("Test", _ => { });
        builder.Services.AddAuthorization();

        await using var app = builder.Build();
        app.UseAuthentication();
        app.UseAuthorization();
        app.MapControllers();
        await app.StartAsync();
        using (var scope = app.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            db.Patients.AddRange(
                new Patient { Id = "3", FirstName = "Ana", LastName = "Bosic", Email = "ana3@example.test" },
                new Patient { Id = "1", FirstName = "Ana", LastName = "Bosic", Email = "ana1@example.test" },
                new Patient { Id = "2", FirstName = "Ana", LastName = "Kovac", Email = "ana2@example.test" },
                new Patient { Id = "4", FirstName = "Marko", LastName = "Bosic", Email = "marko@example.test" });
            await db.SaveChangesAsync();
        }

        var addresses = app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>()!;
        using var client = new HttpClient { BaseAddress = new Uri(Assert.Single(addresses.Addresses)) };
        const string url = "/api/Patient";

        var all = await client.GetFromJsonAsync<PagedResult<PatientModel>>(url);
        Assert.Equal(4, all!.TotalCount);
        Assert.Equal(4, all.ResultList.Count);

        var first = await client.GetFromJsonAsync<PagedResult<PatientModel>>(
            $"{url}?NameGTE=Ana&LastNameGTE=Bosic&Page=0&PageSize=1");
        var second = await client.GetFromJsonAsync<PagedResult<PatientModel>>(
            $"{url}?NameGTE=Ana&LastNameGTE=Bosic&Page=1&PageSize=1");
        Assert.Equal(2, first!.TotalCount);
        Assert.Equal(2, second!.TotalCount);
        Assert.Equal("1", Assert.Single(first.ResultList).PatientId);
        Assert.Equal("3", Assert.Single(second.ResultList).PatientId);

        var noMatch = await client.GetFromJsonAsync<PagedResult<PatientModel>>($"{url}?NameGTE=marko%40example.test");
        Assert.Empty(noMatch!.ResultList);
        Assert.Equal(0, noMatch.TotalCount);
        var beyond = await client.GetFromJsonAsync<PagedResult<PatientModel>>(
            $"{url}?Page=2147483647&PageSize=100");
        Assert.Equal(4, beyond!.TotalCount);
        Assert.Empty(beyond.ResultList);

        foreach (var query in new[] { "Page=-1&PageSize=1", "Page=0&PageSize=0", "Page=0&PageSize=101", "Page=0", "PageSize=1" })
            Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync($"{url}?{query}")).StatusCode);

        using (var scope = app.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            db.Patients.AddRange(Enumerable.Range(0, 101).Select(i =>
                new Patient { Id = $"bulk-{i:D3}", FirstName = "Bulk", LastName = "Patient" }));
            await db.SaveChangesAsync();
        }
        var defaultPage = await client.GetFromJsonAsync<PagedResult<PatientModel>>($"{url}?NameGTE=Bulk");
        var lastPage = await client.GetFromJsonAsync<PagedResult<PatientModel>>($"{url}?NameGTE=Bulk&Page=1&PageSize=100");
        Assert.Equal(101, defaultPage!.TotalCount);
        Assert.Equal(100, defaultPage.ResultList.Count);
        Assert.Single(lastPage!.ResultList);
    }

    private sealed class DoctorAuthenticationHandler(
        IOptionsMonitor<AuthenticationSchemeOptions> options,
        ILoggerFactory logger,
        UrlEncoder encoder) : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
    {
        protected override Task<AuthenticateResult> HandleAuthenticateAsync()
        {
            var identity = new ClaimsIdentity(
                new[] { new Claim(ClaimTypes.NameIdentifier, "doctor"), new Claim(ClaimTypes.Role, "Doctor") },
                Scheme.Name);
            return Task.FromResult(AuthenticateResult.Success(
                new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
        }

    }

    private sealed class SearchablePatientService(
        ApplicationDbContext db, IMapper mapper, UserManager<User> users) : PatientService(db, mapper, users)
    {
        public IQueryable<Patient> Order(IQueryable<Patient> query) => OrderForPaging(query);
    }
}
