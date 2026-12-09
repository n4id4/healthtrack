using API;
using Application.Services.Patient;
using Domain.Entities;
using API.Services;
using Infrastructure.Data;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.IdentityModel.Tokens;
using System.Text;
using System.Threading.RateLimiting;

var builder = WebApplication.CreateBuilder(args);

// Add services to the container.

// Configure DbContext
var connectionString = builder.Configuration.GetConnectionString("DefaultConnection");
if (string.IsNullOrWhiteSpace(connectionString))
    throw new InvalidOperationException("ConnectionStrings:DefaultConnection is required.");
builder.Services.AddDbContext<ApplicationDbContext>(options =>
    options.UseSqlServer(connectionString));

// Configure Identity
builder.Services.AddIdentity<User, IdentityRole>(options =>
{
    // Password settings
    options.Password.RequireDigit = true;
    options.Password.RequireLowercase = true;
    options.Password.RequireUppercase = true;
    options.Password.RequireNonAlphanumeric = false;
    options.Password.RequiredLength = 6;
})
.AddEntityFrameworkStores<ApplicationDbContext>()
.AddDefaultTokenProviders();

// Configure JWT Authentication
builder.Services.AddScoped<TokenRevocationService>();
builder.Services.AddScoped<IMedicationCatalogService, MedicationCatalogService>();
var jwtSettings = builder.Configuration.GetSection("JwtSettings");
var secretKey = jwtSettings["SecretKey"];
if (string.IsNullOrWhiteSpace(secretKey) || Encoding.UTF8.GetByteCount(secretKey) < 32)
    throw new InvalidOperationException("JwtSettings:SecretKey must contain at least 32 bytes.");
if (string.IsNullOrWhiteSpace(jwtSettings["Issuer"]) || string.IsNullOrWhiteSpace(jwtSettings["Audience"]))
    throw new InvalidOperationException("JwtSettings:Issuer and JwtSettings:Audience are required.");
if (!int.TryParse(jwtSettings["ExpirationMinutes"], out var expirationMinutes) || expirationMinutes <= 0)
    throw new InvalidOperationException("JwtSettings:ExpirationMinutes must be a positive integer.");

builder.Services.AddAuthentication(options =>
{
    options.DefaultAuthenticateScheme = JwtBearerDefaults.AuthenticationScheme;
    options.DefaultChallengeScheme = JwtBearerDefaults.AuthenticationScheme;
})
.AddJwtBearer(options =>
{
    options.Events = new JwtBearerEvents
    {
        OnTokenValidated = context =>
            context.HttpContext.RequestServices.GetRequiredService<TokenRevocationService>()
                .ValidateAsync(context)
    };
    options.TokenValidationParameters = new TokenValidationParameters
    {
        ValidateIssuer = true,
        ValidateAudience = true,
        ValidateLifetime = true,
        ValidateIssuerSigningKey = true,
        ValidIssuer = jwtSettings["Issuer"],
        ValidAudience = jwtSettings["Audience"],
        IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(secretKey!)),
        ClockSkew = TimeSpan.Zero // Eliminise toleranciju na expiry vrijeme
    };
});

builder.Services.AddAuthorization();

var heartRisk = builder.Configuration.GetSection("HeartRisk").Get<HeartRiskOptions>();
if (heartRisk is null || string.IsNullOrWhiteSpace(heartRisk.ModelPath) ||
    !(heartRisk.ModerateThreshold > 0 && heartRisk.ModerateThreshold < heartRisk.HighThreshold &&
      heartRisk.HighThreshold <= 1) || heartRisk.DuplicateWindowDays <= 0)
    throw new InvalidOperationException("HeartRisk settings must include a model path, valid thresholds and a positive duplicate window.");

builder.Services.AddSingleton<HeartRiskModelLoader>();
builder.Services.AddSingleton<HeartRiskPredictor>();

builder.Services.AddSingleton<Microsoft.ML.ITransformer>(services =>
{
    var configuration = services.GetRequiredService<IConfiguration>();
    var environment = services.GetRequiredService<IWebHostEnvironment>();

    var configuredPath = configuration["HeartRisk:ModelPath"];

    if (string.IsNullOrWhiteSpace(configuredPath))
    {
        throw new InvalidOperationException(
            "Putanja do modela nije postavljena u HeartRisk:ModelPath."
        );
    }

    var modelPath = Path.GetFullPath(
        configuredPath,
        environment.ContentRootPath
    );

    var loader = services.GetRequiredService<HeartRiskModelLoader>();
    return loader.Load(modelPath);
});

builder.Services.AddHostedService<TherapyReminderService>();
if (builder.Configuration.GetValue<bool>("AppointmentEmailQueue:Enabled"))
{
    AppointmentEmailQueue.CreateFactory(builder.Configuration);
    builder.Services.AddHostedService<AppointmentEmailPublisher>();
}
builder.Services.Configure<EmailSettings>(builder.Configuration.GetSection("Email"));
var emailProvider = builder.Configuration["Email:Provider"];
if (string.Equals(emailProvider, "Mailtrap", StringComparison.OrdinalIgnoreCase))
{
    builder.Services.AddHttpClient<IEmailSender, MailtrapEmailSender>(client => client.Timeout = TimeSpan.FromSeconds(15));
}
else if (string.Equals(emailProvider, "Smtp", StringComparison.OrdinalIgnoreCase))
{
    builder.Services.AddTransient<IEmailSender, SmtpEmailSender>();
}
else
{
    throw new InvalidOperationException("Email:Provider must be Smtp or Mailtrap.");
}
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.AddPolicy("PasswordReset", httpContext =>
        RateLimitPartition.GetFixedWindowLimiter(
            httpContext.Connection.RemoteIpAddress?.ToString() ?? "unknown",
            _ => new FixedWindowRateLimiterOptions
            {
                AutoReplenishment = true,
                PermitLimit = 10,
                QueueLimit = 0,
                Window = TimeSpan.FromMinutes(10)
            }));
});

// Configure AutoMapper
builder.Services.AddAutoMapper(cfg =>
{
    cfg.AddProfile<Application.Mappings.MappingProfile>();
});

builder.Services.AddControllers();
// Learn more about configuring Swagger/OpenAPI at https://aka.ms/aspnetcore/swashbuckle
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(c =>
{
    // Dodaj JWT autentikaciju u Swagger
    c.AddSecurityDefinition("Bearer", new Microsoft.OpenApi.Models.OpenApiSecurityScheme
    {
        Name = "Authorization",
        Type = Microsoft.OpenApi.Models.SecuritySchemeType.Http,
        Scheme = "Bearer",
        BearerFormat = "JWT",
        In = Microsoft.OpenApi.Models.ParameterLocation.Header,
        Description = "Unesite JWT token u format: Bearer {token}"
    });

    c.AddSecurityRequirement(new Microsoft.OpenApi.Models.OpenApiSecurityRequirement
    {
        {
            new Microsoft.OpenApi.Models.OpenApiSecurityScheme
            {
                Reference = new Microsoft.OpenApi.Models.OpenApiReference
                {
                    Type = Microsoft.OpenApi.Models.ReferenceType.SecurityScheme,
                    Id = "Bearer"
                }
            },
            Array.Empty<string>()
        }
    });
});

builder.Services.AddTransient<IPatientService, PatientService>();
builder.Services.AddTransient<IDoctorProfileService, DoctorProfileService>();
builder.Services.AddTransient<IDiagnosisService, DiagnosisService>();
builder.Services.AddTransient<ITherapyService, TherapyService>();
builder.Services.AddTransient<IJournalService, JournalService>();
builder.Services.AddTransient<IAppointmentService, AppointmentService>();
builder.Services.AddScoped<IAppointmentAnalyticsService, AppointmentAnalyticsService>();
builder.Services.AddTransient<INotificationService, NotificationService>();
builder.Services.AddTransient<IPatientParameterService, PatientParameterService>();
builder.Services.AddScoped<HeartRiskPatientDataService>();
builder.Services.AddScoped<HeartRiskInputPreparationService>();
builder.Services.AddScoped<HeartRiskAssessmentService>();
builder.Services.Configure<HeartRiskOptions>(builder.Configuration.GetSection("HeartRisk"));
builder.Services.AddScoped<HeartRiskRecommendationService>();
builder.Services.AddScoped<AppointmentReminderService>();

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    using var scope = app.Services.CreateScope();
    var dbContext = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
    dbContext.Database.Migrate();
    await DevelopmentDataSeeder.SeedAsync(scope.ServiceProvider);
    await ReviewerStartupSeeder.SeedAsync(scope.ServiceProvider);
}

// Configure the HTTP request pipeline.
if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

// Komentirano za development kako bi Flutter mogao pristupiti preko HTTP
// app.UseHttpsRedirection();

app.UseRouting();
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();

app.MapControllers();

app.Run();
