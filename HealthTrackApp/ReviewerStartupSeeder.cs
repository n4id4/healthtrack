using System.Net.Mail;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace API;

public static class ReviewerStartupSeeder
{
    private static readonly string[] ReviewerEmails =
    {
        "elmir.babovic@edu.fit.ba",
        "denis@edu.fit.ba",
        "amel.music@edu.fit.ba",
        "adil.eminagic@edu.fit.ba",
        "adil@edu.fit.ba"
    };

    public static Task SeedAsync(IServiceProvider services) =>
        SeedAsync(services, ReviewerEmails, DevelopmentDataSeeder.DemoPassword);

    public static async Task SeedAsync(IServiceProvider services, IEnumerable<string> reviewerEmails, string password)
    {
        var emails = reviewerEmails.Select(email => email?.Trim() ?? "").ToArray();
        if (string.IsNullOrWhiteSpace(password) || emails.Length == 0 ||
            emails.Any(email => !MailAddress.TryCreate(email, out var address) ||
                !string.Equals(address.Address, email, StringComparison.OrdinalIgnoreCase) ||
                !email.EndsWith("@edu.fit.ba", StringComparison.OrdinalIgnoreCase)) ||
            emails.Distinct(StringComparer.OrdinalIgnoreCase).Count() != emails.Length)
            throw new InvalidOperationException("Reviewer emails must be unique, valid edu.fit.ba addresses.");

        var db = services.GetRequiredService<ApplicationDbContext>();
        var users = services.GetRequiredService<UserManager<User>>();
        var reviewers = new List<Patient>();
        foreach (var email in emails)
        {
            var existing = await users.FindByEmailAsync(email);
            if (existing is null)
                continue;
            if (existing is not Patient patient || !await users.IsInRoleAsync(patient, "Patient"))
                throw new InvalidOperationException(
                    "A reviewer email belongs to an existing non-demo patient or another user type; no account was changed.");
            var isNamedDemo = patient.FirstName == "Demo" && patient.LastName == "Pregled";
            var wasSeeded = await db.DemoSeedStates.AnyAsync(x => x.Name == $"reviewer-demo-v1:{patient.Id}");
            if (!isNamedDemo && !wasSeeded)
                throw new InvalidOperationException(
                    "A reviewer email belongs to an existing non-demo patient or another user type; no account was changed.");
        }

        foreach (var email in emails)
        {
            var patient = await users.FindByEmailAsync(email) as Patient;
            if (patient is null)
            {
                await using var transaction = await db.Database.BeginTransactionAsync();
                patient = new Patient
                {
                    UserName = email,
                    Email = email,
                    FirstName = "Demo",
                    LastName = "Pregled",
                    DateOfBirth = new DateTime(1980, 1, 1, 0, 0, 0, DateTimeKind.Utc),
                    Gender = "M"
                };
                var created = await users.CreateAsync(patient, password);
                if (!created.Succeeded)
                    throw new InvalidOperationException("Reviewer account creation failed: " +
                        string.Join("; ", created.Errors.Select(error => error.Code)));
                var role = await users.AddToRoleAsync(patient, "Patient");
                if (!role.Succeeded)
                    throw new InvalidOperationException("Reviewer role assignment failed: " +
                        string.Join("; ", role.Errors.Select(error => error.Code)));
                await transaction.CommitAsync();
            }
            reviewers.Add(patient);
        }

        foreach (var patient in reviewers)
            await ReviewerDemoDataSeeder.SeedAsync(db, patient.Id);
    }
}
