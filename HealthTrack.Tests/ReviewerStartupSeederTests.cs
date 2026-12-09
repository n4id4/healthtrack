using API;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;

namespace HealthTrack.Tests;

public class ReviewerStartupSeederTests
{
    private static ServiceProvider CreateProvider()
    {
        var services = new ServiceCollection();
        services.AddLogging();
        services.AddDbContext<ApplicationDbContext>(options =>
            options.UseInMemoryDatabase(Guid.NewGuid().ToString())
                .ConfigureWarnings(w => w.Ignore(InMemoryEventId.TransactionIgnoredWarning)));
        services.AddIdentityCore<User>().AddRoles<IdentityRole>()
            .AddEntityFrameworkStores<ApplicationDbContext>();
        return services.BuildServiceProvider();
    }

    [Fact]
    public async Task DefaultReviewers_AreCreatedAndSeededOnce()
    {
        using var provider = CreateProvider();
        var db = provider.GetRequiredService<ApplicationDbContext>();
        var users = provider.GetRequiredService<UserManager<User>>();
        await provider.GetRequiredService<RoleManager<IdentityRole>>()
            .CreateAsync(new IdentityRole("Patient"));
        db.Doctors.Add(new Doctor { Id = "doctor", NormalizedEmail = "DOCTOR@HEALTHTRACK.LOCAL" });
        db.Medications.Add(new Medication { Name = "Losartan" });
        await db.SaveChangesAsync();

        await ReviewerStartupSeeder.SeedAsync(provider);
        Assert.Equal(5, await db.Patients.CountAsync());
        Assert.Equal(1050, await db.PatientParameters.CountAsync());
        Assert.Equal(5, await db.DemoSeedStates.CountAsync());
        var reviewers = await db.Patients.ToListAsync();
        foreach (var reviewer in reviewers)
        {
            Assert.True(await users.IsInRoleAsync(reviewer, "Patient"));
            Assert.True(await users.CheckPasswordAsync(reviewer, DevelopmentDataSeeder.DemoPassword));
        }
        var first = reviewers[0];
        var originalHash = first.PasswordHash;
        first.FirstName = "Changed";
        Assert.True((await users.UpdateAsync(first)).Succeeded);

        await ReviewerStartupSeeder.SeedAsync(provider);
        Assert.Equal(5, await db.Patients.CountAsync());
        Assert.Equal(1050, await db.PatientParameters.CountAsync());
        Assert.Equal(originalHash, first.PasswordHash);
        Assert.Equal("Changed", first.FirstName);
    }

    [Theory]
    [InlineData("invalid")]
    [InlineData("same@edu.fit.ba,same@edu.fit.ba")]
    public async Task InvalidInput_IsRejectedWithoutCreatingAccounts(string input)
    {
        using var provider = CreateProvider();
        await Assert.ThrowsAsync<InvalidOperationException>(
            () => ReviewerStartupSeeder.SeedAsync(provider, input.Split(','), "Testing123!"));
        Assert.Empty(await provider.GetRequiredService<ApplicationDbContext>().Patients.ToListAsync());
    }

    [Fact]
    public async Task ExistingNonDemoAccount_IsNotChangedOrSeeded()
    {
        using var provider = CreateProvider();
        var db = provider.GetRequiredService<ApplicationDbContext>();
        var users = provider.GetRequiredService<UserManager<User>>();
        await provider.GetRequiredService<RoleManager<IdentityRole>>()
            .CreateAsync(new IdentityRole("Patient"));
        var patient = new Patient
        {
            Id = "real", UserName = "real@edu.fit.ba", Email = "real@edu.fit.ba",
            FirstName = "Existing", LastName = "Patient"
        };
        Assert.True((await users.CreateAsync(patient, "Testing123!")).Succeeded);
        Assert.True((await users.AddToRoleAsync(patient, "Patient")).Succeeded);
        await Assert.ThrowsAsync<InvalidOperationException>(
            () => ReviewerStartupSeeder.SeedAsync(provider,
                new[] { "new@edu.fit.ba", "real@edu.fit.ba" }, "Testing123!"));
        Assert.Empty(await db.PatientParameters.ToListAsync());
        Assert.Equal("Existing", (await db.Patients.SingleAsync()).FirstName);
    }
}
