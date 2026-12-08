using API.Services;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;

namespace HealthTrack.Tests;

public class HeartRiskRecommendationTests
{
    private static ApplicationDbContext CreateDb() =>
        new(new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options);

    private static HeartRiskRecommendationService CreateService(ApplicationDbContext db, IEmailSender? email = null) =>
        new(db, Options.Create(new HeartRiskOptions
        {
            ModerateThreshold = 0.10f, HighThreshold = 0.20f, DuplicateWindowDays = 30
        }), email ?? new FakeEmailSender(), NullLogger<HeartRiskRecommendationService>.Instance);

    [Theory]
    [InlineData(0.099f, HeartRiskBand.Low)]
    [InlineData(0.10f, HeartRiskBand.Moderate)]
    [InlineData(0.199f, HeartRiskBand.Moderate)]
    [InlineData(0.20f, HeartRiskBand.High)]
    public void Classify_UsesBandBoundaries(float p, HeartRiskBand expected) =>
        Assert.Equal(expected, HeartRiskBandCalculator.Classify(p, 0.10f, 0.20f));

    [Theory]
    [InlineData(0f, 0.2f)]
    [InlineData(0.2f, 0.1f)]
    [InlineData(0.1f, 1.5f)]
    public void Classify_InvalidThresholds_Throw(float moderate, float high) =>
        Assert.Throws<ArgumentException>(() =>
            HeartRiskBandCalculator.Classify(0.5f, moderate, high));

    [Fact]
    public async Task Low_CreatesNothing()
    {
        using var db = CreateDb();
        var outcome = await CreateService(db).CreateAsync("p1", 0.05f);

        Assert.False(outcome.Created);
        Assert.Empty(db.Recommendations);
        Assert.Empty(db.Notifications);
    }

    [Fact]
    public async Task Moderate_CreatesRecommendationAndWarningNotification()
    {
        using var db = CreateDb();
        AddPatient(db, emailEnabled: false);
        var outcome = await CreateService(db).CreateAsync("p1", 0.15f);

        Assert.True(outcome.Created);
        Assert.Single(db.Recommendations);
        var n = Assert.Single(db.Notifications);
        Assert.Equal("Warning", n.Type);
        Assert.False(n.SendEmail);
    }

    [Fact]
    public async Task High_CreatesAlertNotification()
    {
        using var db = CreateDb();
        AddPatient(db, emailEnabled: false);
        await CreateService(db).CreateAsync("p1", 0.30f);

        Assert.Equal("Alert", Assert.Single(db.Notifications).Type);
    }

    [Fact]
    public async Task SecondCallInsideWindow_DoesNotDuplicate()
    {
        using var db = CreateDb();
        AddPatient(db, emailEnabled: false);
        var service = CreateService(db);

        await service.CreateAsync("p1", 0.15f);
        var second = await service.CreateAsync("p1", 0.12f);

        Assert.False(second.Created);
        Assert.Single(db.Recommendations);
        Assert.Single(db.Notifications);
    }

    [Fact]
    public async Task HigherBandInsideWindow_IsStillCreated()
    {
        using var db = CreateDb();
        var service = CreateService(db);

        await service.CreateAsync("p1", 0.15f);
        var second = await service.CreateAsync("p1", 0.25f);

        Assert.True(second.Created);
        Assert.Equal(2, db.Recommendations.Count());
    }

    [Fact]
    public async Task OldRecommendation_DoesNotBlockNewOne()
    {
        using var db = CreateDb();
        db.Recommendations.Add(new Recommendation
        {
            PatientId = "p1",
            RiskType = HeartRiskRecommendationService.RiskType,
            Probability = 0.15m,
            CreatedAt = DateTime.UtcNow.AddDays(-40)
        });
        await db.SaveChangesAsync();

        var outcome = await CreateService(db).CreateAsync("p1", 0.15f);

        Assert.True(outcome.Created);
    }

    private sealed class FakeEmailSender : IEmailSender
    {
        public List<string> Sent { get; } = new();

        public Task SendEmailAsync(string to, string subject, string textBody,
            string htmlBody, CancellationToken cancellationToken)
        {
            Sent.Add(to);
            return Task.CompletedTask;
        }
    }

    private static Patient AddPatient(ApplicationDbContext db, bool emailEnabled)
    {
        var patient = new Patient
        {
            Id = "p1",
            Email = "p1@example.com",
            UserName = "p1@example.com",
            HeartRiskEmailEnabled = emailEnabled
        };
        db.Patients.Add(patient);
        db.SaveChanges();
        return patient;
    }

    [Fact]
    public async Task EmailDisabledByDefault_NoEmailSent()
    {
        using var db = CreateDb();
        AddPatient(db, emailEnabled: false);
        var email = new FakeEmailSender();

        await CreateService(db, email).CreateAsync("p1", 0.15f);

        Assert.Empty(email.Sent);
        Assert.False(Assert.Single(db.Notifications).SendEmail);
    }

    [Fact]
    public async Task EmailEnabled_SendsEmailAndFlagsNotification()
    {
        using var db = CreateDb();
        AddPatient(db, emailEnabled: true);
        var email = new FakeEmailSender();

        await CreateService(db, email).CreateAsync("p1", 0.15f);

        Assert.Equal("p1@example.com", Assert.Single(email.Sent));
        Assert.True(Assert.Single(db.Notifications).SendEmail);
    }
}
