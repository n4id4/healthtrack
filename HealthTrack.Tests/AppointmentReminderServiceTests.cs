using API.Services;
using Application.DTOs;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.DependencyInjection;

namespace HealthTrack.Tests;

public class AppointmentReminderServiceTests
{
    [Fact]
    public async Task QueuedReminder_SavesNotificationAndEmailWithoutCallingSender()
    {
        await using var db = CreateDb();
        await Seed(db, "patient@example.com");
        var sender = new RecordingSender();
        var service = CreateService(db, sender, queued: true);

        var result = await service.SendAsync("doctor", 1,
            new AppointmentReminderRequest { SendEmail = true, Message = "<hello>" }, default);

        Assert.Equal(AppointmentReminderStatus.Queued, result);
        Assert.False(sender.Called);
        var notification = Assert.Single(await db.Notifications.ToListAsync());
        var email = Assert.Single(await db.AppointmentEmailOutbox.ToListAsync());
        Assert.True(notification.SendEmail);
        Assert.Equal("patient@example.com", email.Recipient);
        Assert.Contains("&lt;hello&gt;", email.HtmlBody);
        Assert.Null(email.PublishedAt);
        Assert.Null(email.SentAt);
    }

    [Theory]
    [InlineData(false, "patient@example.com", AppointmentReminderStatus.NotificationOnly)]
    [InlineData(true, null, AppointmentReminderStatus.NoEmailAddress)]
    public async Task NotificationOnly_DoesNotCreateEmail(bool sendEmail, string? address, AppointmentReminderStatus expected)
    {
        await using var db = CreateDb();
        await Seed(db, address);
        var sender = new RecordingSender();

        var result = await CreateService(db, sender, true).SendAsync("doctor", 1,
            new AppointmentReminderRequest { SendEmail = sendEmail }, default);

        Assert.Equal(expected, result);
        Assert.Single(await db.Notifications.ToListAsync());
        Assert.Empty(await db.AppointmentEmailOutbox.ToListAsync());
        Assert.False(sender.Called);
    }

    [Fact]
    public async Task OtherDoctorsAppointment_IsNotFoundAndDoesNotSaveAnything()
    {
        await using var db = CreateDb();
        await Seed(db, "patient@example.com");
        var result = await CreateService(db, new RecordingSender(), true).SendAsync("other", 1,
            new AppointmentReminderRequest { SendEmail = true }, default);
        Assert.Equal(AppointmentReminderStatus.NotFound, result);
        Assert.Empty(await db.Notifications.ToListAsync());
        Assert.Empty(await db.AppointmentEmailOutbox.ToListAsync());
    }

    [Fact]
    public async Task DisabledQueue_PreservesSynchronousEmail()
    {
        await using var db = CreateDb();
        await Seed(db, "patient@example.com");
        var sender = new RecordingSender();
        var result = await CreateService(db, sender, false).SendAsync("doctor", 1,
            new AppointmentReminderRequest { SendEmail = true }, default);
        Assert.Equal(AppointmentReminderStatus.Sent, result);
        Assert.True(sender.Called);
        Assert.Empty(await db.AppointmentEmailOutbox.ToListAsync());
    }

    [Fact]
    public async Task Publisher_WhenBrokerUnavailable_LeavesEmailPending()
    {
        var databaseName = Guid.NewGuid().ToString();
        using var services = new ServiceCollection()
            .AddDbContext<ApplicationDbContext>(options => options.UseInMemoryDatabase(databaseName))
            .BuildServiceProvider();
        var id = Guid.NewGuid();
        using (var scope = services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            db.AppointmentEmailOutbox.Add(new AppointmentEmailOutbox
            {
                Id = id, Recipient = "patient@example.com", Subject = "Reminder",
                TextBody = "Text", HtmlBody = "HTML", CreatedAt = DateTime.UtcNow
            });
            await db.SaveChangesAsync();
        }

        var configuration = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["RabbitMQ:Host"] = "127.0.0.1",
            ["RabbitMQ:Port"] = "1",
            ["RabbitMQ:Username"] = "test",
            ["RabbitMQ:Password"] = "test"
        }).Build();
        var logger = new ErrorSignalLogger<AppointmentEmailPublisher>();
        using var publisher = new AppointmentEmailPublisher(
            services.GetRequiredService<IServiceScopeFactory>(), configuration, logger);
        await publisher.StartAsync(default);
        try
        {
            await logger.Error.Task.WaitAsync(TimeSpan.FromSeconds(20));
        }
        finally
        {
            await publisher.StopAsync(default);
        }
        using var checkScope = services.CreateScope();
        var saved = await checkScope.ServiceProvider.GetRequiredService<ApplicationDbContext>()
            .AppointmentEmailOutbox.SingleAsync(x => x.Id == id);
        Assert.Null(saved.PublishedAt);
        Assert.Null(saved.SentAt);
    }

    private static ApplicationDbContext CreateDb() =>
        new(new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString()).Options);

    private static async Task Seed(ApplicationDbContext db, string? address)
    {
        db.Patients.Add(new Patient { Id = "patient", Email = address });
        db.Doctors.Add(new Doctor { Id = "doctor" });
        db.Appointments.Add(new Appointment
        {
            Id = 1, PatientId = "patient", DoctorId = "doctor",
            AppointmentDate = DateTime.UtcNow, AppointmentType = "Kontrola"
        });
        await db.SaveChangesAsync();
        db.ChangeTracker.Clear();
    }

    private static AppointmentReminderService CreateService(ApplicationDbContext db, IEmailSender sender, bool queued)
    {
        var configuration = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["AppointmentEmailQueue:Enabled"] = queued.ToString()
        }).Build();
        return new AppointmentReminderService(db, sender, NullLogger<AppointmentReminderService>.Instance, configuration);
    }

    private sealed class RecordingSender : IEmailSender
    {
        public bool Called { get; private set; }
        public Task SendEmailAsync(string to, string subject, string textBody, string htmlBody, CancellationToken cancellationToken)
        {
            Called = true;
            return Task.CompletedTask;
        }
    }

    private sealed class ErrorSignalLogger<T> : ILogger<T>
    {
        public TaskCompletionSource Error { get; } = new(TaskCreationOptions.RunContinuationsAsynchronously);
        public IDisposable? BeginScope<TState>(TState state) where TState : notnull => null;
        public bool IsEnabled(LogLevel logLevel) => true;
        public void Log<TState>(LogLevel logLevel, EventId eventId, TState state,
            Exception? exception, Func<TState, Exception?, string> formatter)
        {
            if (logLevel == LogLevel.Error) Error.TrySetResult();
        }
    }
}
