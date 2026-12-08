using Domain.Entities;
using Infrastructure.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace API.Services;

public sealed record HeartRiskRecommendationOutcome(HeartRiskBand Band, bool Created);

public class HeartRiskRecommendationService
{
    public const string RiskType = "CoronaryHeartDisease10Y";

    private readonly ApplicationDbContext _db;
    private readonly HeartRiskOptions _options;
    private readonly IEmailSender _emailSender;
    private readonly ILogger<HeartRiskRecommendationService> _logger;

    public HeartRiskRecommendationService(
        ApplicationDbContext db,
        IOptions<HeartRiskOptions> options,
        IEmailSender emailSender,
        ILogger<HeartRiskRecommendationService> logger)
    {
        _db = db;
        _options = options.Value;
        _emailSender = emailSender;
        _logger = logger;
    }

    public async Task<HeartRiskRecommendationOutcome> CreateAsync(
        string patientId,
        float probability,
        CancellationToken cancellationToken = default)
    {
        var band = HeartRiskBandCalculator.Classify(
            probability, _options.ModerateThreshold, _options.HighThreshold);

        if (band == HeartRiskBand.Low)
            return new(band, false);

        var since = DateTime.UtcNow.AddDays(-_options.DuplicateWindowDays);

        var recentProbabilities = await _db.Recommendations
            .Where(r => r.PatientId == patientId
                        && r.RiskType == RiskType
                        && r.CreatedAt >= since)
            .Select(r => r.Probability)
            .ToListAsync(cancellationToken);

        var alreadyCovered = recentProbabilities.Any(p =>
            HeartRiskBandCalculator.Classify(
                (float)p, _options.ModerateThreshold, _options.HighThreshold) >= band);

        if (alreadyCovered)
            return new(band, false);

        var percent = (probability * 100).ToString("0.#", System.Globalization.CultureInfo.InvariantCulture);
        var high = band == HeartRiskBand.High;

        var title = high
            ? "Heart health: higher estimated risk"
            : "Heart health check suggested";

        var message =
            $"Based on your latest blood pressure, weight, height, age and sex, a research prototype " +
            $"estimates your 10-year coronary heart disease risk at about {percent}%. " +
            "This is not a diagnosis. " +
            (high
                ? "Please consider booking a check-up with your doctor soon. "
                : "Consider discussing it with your doctor at your next visit. ") +
            "General preventive steps: stay physically active, limit salt, avoid smoking, " +
            "maintain a healthy weight and keep measuring your blood pressure regularly.";

        var patient = await _db.Patients
            .AsNoTracking()
            .Where(p => p.Id == patientId)
            .Select(p => new { p.Email, p.HeartRiskEmailEnabled, p.InAppNotificationsEnabled })
            .FirstOrDefaultAsync(cancellationToken);

        var sendEmail = patient is { HeartRiskEmailEnabled: true }
            && !string.IsNullOrWhiteSpace(patient.Email);

        _db.Recommendations.Add(new Recommendation
        {
            PatientId = patientId,
            Title = title,
            Message = message,
            RiskType = RiskType,
            Probability = (decimal)probability,
            CreatedAt = DateTime.UtcNow
        });

        if (patient?.InAppNotificationsEnabled == true)
        {
            _db.Notifications.Add(new Notification
            {
                UserId = patientId,
                Title = title,
                Message = message,
                Type = high ? "Alert" : "Warning",
                SendEmail = sendEmail,
                CreatedAt = DateTime.UtcNow
            });
        }

        await _db.SaveChangesAsync(cancellationToken);

        if (sendEmail)
        {
            try
            {
                await _emailSender.SendEmailAsync(
                    patient!.Email!,
                    title,
                    $"{message}\n\nHealthTrack",
                    $"<p>{System.Net.WebUtility.HtmlEncode(message)}</p><p>HealthTrack</p>",
                    cancellationToken);
            }
            catch (Exception exception) when (exception is not OperationCanceledException)
            {
                _logger.LogWarning(exception, "Heart risk email for patient {PatientId} failed.", patientId);
            }
        }

        return new(band, true);
    }
}
