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

public class MedicationControllerTests
{
    [Fact]
    public async Task Catalog_ProtectsUsedMedication_AndRespectsRoles()
    {
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        var name = Guid.NewGuid().ToString();
        builder.Services.AddDbContext<ApplicationDbContext>(o => o.UseInMemoryDatabase(name));
        builder.Services.AddIdentityCore<User>().AddEntityFrameworkStores<ApplicationDbContext>();
        builder.Services.AddScoped<IMedicationCatalogService, MedicationCatalogService>();
        builder.Services.AddScoped<ITherapyService, TherapyService>();
        builder.Services.AddControllers().AddApplicationPart(typeof(MedicationController).Assembly);
        builder.Services.AddAuthentication("Test").AddScheme<AuthenticationSchemeOptions, Handler>("Test", _ => { });
        builder.Services.AddAuthorization();
        await using var app = builder.Build();
        app.UseAuthentication(); app.UseAuthorization(); app.MapControllers();
        await app.StartAsync();
        using (var scope = app.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            db.Patients.Add(new Patient { Id = "patient" });
            await db.SaveChangesAsync();
        }
        var addresses = app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>()!;
        using var client = new HttpClient { BaseAddress = new Uri(Assert.Single(addresses.Addresses)) };
        const string url = "/api/Medication";
        Assert.Equal(HttpStatusCode.Unauthorized, (await client.GetAsync(url)).StatusCode);
        client.DefaultRequestHeaders.Add("X-Test-Role", "Patient");
        Assert.Equal(HttpStatusCode.Forbidden, (await client.GetAsync(url)).StatusCode);
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Doctor");
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync(url, new MedicationRequest())).StatusCode);
        var created = await client.PostAsJsonAsync(url, new MedicationRequest { Name = "Example", SideEffects = "Nausea" });
        Assert.Equal(HttpStatusCode.Created, created.StatusCode);
        var medication = (await created.Content.ReadFromJsonAsync<MedicationResponse>())!;
        Assert.Equal(HttpStatusCode.Conflict, (await client.PostAsJsonAsync(url, new MedicationRequest { Name = " example " })).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PutAsJsonAsync($"{url}/{medication.Id}", new MedicationRequest { Name = "Other" })).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.DeleteAsync($"{url}/{medication.Id}")).StatusCode);
        var searchPage = await client.GetFromJsonAsync<PagedResult<MedicationResponse>>($"{url}?search=xamp&page=0&pageSize=1");
        Assert.Equal(1, searchPage!.TotalCount);
        Assert.Single(searchPage.ResultList);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync($"{url}?pageSize=101")).StatusCode);
        using (var scope = app.Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            db.Medications.AddRange(Enumerable.Range(0, 101).Select(i => new Medication { Name = $"Bulk {i:D3}" }));
            await db.SaveChangesAsync();
        }
        var firstPage = await client.GetFromJsonAsync<PagedResult<MedicationResponse>>($"{url}?search=Bulk");
        var lastPage = await client.GetFromJsonAsync<PagedResult<MedicationResponse>>($"{url}?search=Bulk&page=1&pageSize=100");
        Assert.Equal(101, firstPage!.TotalCount);
        Assert.Equal(100, firstPage.ResultList.Count);
        Assert.Single(lastPage!.ResultList);
        var therapyUrl = "/api/Therapy/patients/patient";
        Assert.Equal(HttpStatusCode.OK, (await client.PostAsJsonAsync(therapyUrl, new TherapyInsertRequest { TherapyName = "example", SideEffects = "Nausea" })).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await client.PostAsJsonAsync(therapyUrl, new TherapyInsertRequest { TherapyName = "Example", SideEffects = "Different" })).StatusCode);
        var therapies = await client.GetFromJsonAsync<PagedResult<Application.DTOs.Models.TherapyModel>>(therapyUrl);
        var therapy = Assert.Single(therapies!.ResultList);
        Assert.Equal("Nausea", therapy.SideEffects);
        Assert.Equal(HttpStatusCode.Conflict, (await client.PutAsJsonAsync($"{therapyUrl}/{therapy.Id}",
            new TherapyUpdateRequest { TherapyName = "Example", SideEffects = "Different" })).StatusCode);
        client.DefaultRequestHeaders.Remove("X-Test-Role");
        client.DefaultRequestHeaders.Add("X-Test-Role", "Admin");
        Assert.True((await client.GetFromJsonAsync<MedicationResponse>($"{url}/{medication.Id}"))!.IsUsed);
        Assert.Equal(HttpStatusCode.Conflict, (await client.PutAsJsonAsync($"{url}/{medication.Id}", new MedicationRequest { Name = "Changed" })).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await client.DeleteAsync($"{url}/{medication.Id}")).StatusCode);
        var unused = await client.PostAsJsonAsync(url, new MedicationRequest { Name = "Unused" });
        var unusedItem = (await unused.Content.ReadFromJsonAsync<MedicationResponse>())!;
        Assert.Equal(HttpStatusCode.OK, (await client.PutAsJsonAsync($"{url}/{unusedItem.Id}", new MedicationRequest { Name = "Updated" })).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync($"{url}/{unusedItem.Id}")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync($"{url}/{unusedItem.Id}")).StatusCode);
    }

    private sealed class Handler(IOptionsMonitor<AuthenticationSchemeOptions> options, ILoggerFactory logger, UrlEncoder encoder)
        : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
    {
        protected override Task<AuthenticateResult> HandleAuthenticateAsync()
        {
            if (!Request.Headers.TryGetValue("X-Test-Role", out var role)) return Task.FromResult(AuthenticateResult.NoResult());
            var identity = new ClaimsIdentity(new[] { new Claim(ClaimTypes.NameIdentifier, "user"), new Claim(ClaimTypes.Role, role.ToString()) }, Scheme.Name);
            return Task.FromResult(AuthenticateResult.Success(new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name)));
        }
    }
}
