using System.Text.Json;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

var builder = Host.CreateApplicationBuilder(args);
builder.Services.AddDbContext<ApplicationDbContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection")));
builder.Services.AddIdentityCore<User>(options =>
{
    options.Password.RequireDigit = true;
    options.Password.RequireLowercase = true;
    options.Password.RequireUppercase = true;
    options.Password.RequireNonAlphanumeric = false;
    options.Password.RequiredLength = 6;
}).AddRoles<IdentityRole>().AddEntityFrameworkStores<ApplicationDbContext>();

try
{
    var input = await JsonSerializer.DeserializeAsync<ProvisionRequest>(
        Console.OpenStandardInput(), new JsonSerializerOptions { PropertyNameCaseInsensitive = true });
    if (input is null || string.IsNullOrWhiteSpace(input.Password) || input.Emails is null || input.Emails.Length == 0)
        throw new InvalidOperationException("Provide a password and at least one email address.");
    var emails = input.Emails.Select(email => email?.Trim() ?? "").ToArray();
    if (emails.Any(email => !System.Net.Mail.MailAddress.TryCreate(email, out var address) ||
                            !string.Equals(address.Address, email, StringComparison.OrdinalIgnoreCase) ||
                            !email.EndsWith("@edu.fit.ba", StringComparison.OrdinalIgnoreCase)) ||
        emails.Distinct(StringComparer.OrdinalIgnoreCase).Count() != emails.Length)
        throw new InvalidOperationException("Each email must be unique and have the edu.fit.ba domain.");

    using var host = builder.Build();
    using var scope = host.Services.CreateScope();
    var services = scope.ServiceProvider;
    var db = services.GetRequiredService<ApplicationDbContext>();
    var userManager = services.GetRequiredService<UserManager<User>>();
    var roleManager = services.GetRequiredService<RoleManager<IdentityRole>>();
    await using var transaction = await db.Database.BeginTransactionAsync();
    if (!await roleManager.RoleExistsAsync("Patient"))
        throw new InvalidOperationException("The Patient role does not exist. Start the API and wait for initialization.");

    var created = 0;
    var skipped = 0;
    foreach (var email in emails)
    {
        if (await userManager.FindByEmailAsync(email) is not null)
        {
            Console.WriteLine($"Existing account skipped: {email}");
            skipped++;
            continue;
        }

        var user = new Patient
        {
            UserName = email,
            Email = email,
            FirstName = "Demo",
            LastName = "Pregled",
            DateOfBirth = new DateTime(2000, 1, 1, 0, 0, 0, DateTimeKind.Utc),
            Gender = string.Empty
        };
        var result = await userManager.CreateAsync(user, input.Password);
        if (!result.Succeeded)
            throw new InvalidOperationException("Account creation failed: " +
                string.Join("; ", result.Errors.Select(error => error.Description)));
        result = await userManager.AddToRoleAsync(user, "Patient");
        if (!result.Succeeded)
            throw new InvalidOperationException("Role assignment failed: " +
                string.Join("; ", result.Errors.Select(error => error.Description)));
        created++;
    }

    await transaction.CommitAsync();
    Console.WriteLine($"Created {created} patient accounts; skipped {skipped} existing accounts. No emails were sent.");
}
catch (Exception exception)
{
    Console.Error.WriteLine($"Provisioning failed: {exception.Message}");
    Environment.ExitCode = 1;
}

internal sealed record ProvisionRequest(string Password, string[] Emails);
