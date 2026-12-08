using API.Services;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Configuration;

var builder = Host.CreateApplicationBuilder(args);
var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");
if (string.IsNullOrWhiteSpace(connectionString))
    throw new InvalidOperationException("ConnectionStrings:DefaultConnection is required.");
AppointmentEmailQueue.CreateFactory(builder.Configuration);
builder.Services.AddDbContext<ApplicationDbContext>(options =>
    options.UseSqlServer(connectionString));
builder.Services.Configure<EmailSettings>(builder.Configuration.GetSection("Email"));
var provider = builder.Configuration["Email:Provider"];
if (string.Equals(provider, "Mailtrap", StringComparison.OrdinalIgnoreCase))
    builder.Services.AddHttpClient<IEmailSender, MailtrapEmailSender>(client => client.Timeout = TimeSpan.FromSeconds(15));
else if (string.Equals(provider, "Smtp", StringComparison.OrdinalIgnoreCase))
    builder.Services.AddTransient<IEmailSender, SmtpEmailSender>();
else
    throw new InvalidOperationException($"Unknown email provider: {provider}");
builder.Services.AddHostedService<EmailWorker>();
await builder.Build().RunAsync();
