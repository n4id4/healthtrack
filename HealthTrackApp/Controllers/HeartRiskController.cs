using System.Security.Claims;
using API.DTOs;
using API.Services;
using Microsoft.AspNetCore.Authorization;
using Infrastructure.Data;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace API.Controllers;

[ApiController]
[Route("api/heart-risk")]
[Authorize(Roles = "Patient")]
public class HeartRiskController : ControllerBase
{
    private readonly IWebHostEnvironment _environment;
    private readonly ApplicationDbContext _db;

    public HeartRiskController(IWebHostEnvironment environment, ApplicationDbContext db)
    {
        _environment = environment;
        _db = db;
    }

    /// <summary>
    /// Creates an experimental assessment for the logged-in patient.
    /// Available only in the Development environment.
    /// </summary>
    [HttpPost("assessment")]
    [ProducesResponseType(
        typeof(HeartRiskAssessmentResponse),
        StatusCodes.Status200OK
    )]
    [ProducesResponseType(typeof(ProblemDetails), StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status403Forbidden)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<HeartRiskAssessmentResponse>> Assess(
        [FromBody] CreateHeartRiskAssessmentRequest request,
        CancellationToken cancellationToken)
    {
        if (!_environment.IsDevelopment())
            return NotFound();

        var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);

        if (string.IsNullOrWhiteSpace(patientId))
            return Unauthorized();

        cancellationToken.ThrowIfCancellationRequested();

        var assessmentService = HttpContext.RequestServices
            .GetRequiredService<HeartRiskAssessmentService>();

        var result = await assessmentService.AssessAsync(
            patientId,
            request.HasKnownCoronaryDisease
        );

        cancellationToken.ThrowIfCancellationRequested();

        if (!result.PatientFound)
            return NotFound();

        if (result.Probability is not float probability)
        {
            return Problem(
                statusCode: StatusCodes.Status400BadRequest,
                title: "Assessment unavailable",
                detail: string.Join(" ", result.Errors)
            );
        }

        var recommendationService = HttpContext.RequestServices
            .GetRequiredService<HeartRiskRecommendationService>();

        var outcome = await recommendationService.CreateAsync(
            patientId, probability, cancellationToken);

        return Ok(new HeartRiskAssessmentResponse(
            probability,
            ToUtcOffset(result.BloodPressureRecordedAt),
            ToUtcOffset(result.WeightRecordedAt),
            ToUtcOffset(result.HeightRecordedAt),
            result.Notice,
            outcome.Band.ToString(),
            outcome.Created
        ));
    }

    /// <summary>Gets whether heart-risk notifications are also emailed (default: off).</summary>
    [HttpGet("email-preference")]
    [ProducesResponseType(typeof(HeartRiskEmailPreferenceResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<HeartRiskEmailPreferenceResponse>> GetEmailPreference(
        CancellationToken cancellationToken)
    {
        var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
        var patient = await _db.Patients.AsNoTracking()
            .FirstOrDefaultAsync(p => p.Id == patientId, cancellationToken);

        return patient is null
            ? NotFound()
            : Ok(new HeartRiskEmailPreferenceResponse(patient.HeartRiskEmailEnabled));
    }

    /// <summary>Turns email delivery of heart-risk notifications on or off.</summary>
    [HttpPut("email-preference")]
    [ProducesResponseType(typeof(HeartRiskEmailPreferenceResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<HeartRiskEmailPreferenceResponse>> SetEmailPreference(
        [FromBody] HeartRiskEmailPreferenceRequest request,
        CancellationToken cancellationToken)
    {
        var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
        var patient = await _db.Patients
            .FirstOrDefaultAsync(p => p.Id == patientId, cancellationToken);

        if (patient is null)
            return NotFound();

        patient.HeartRiskEmailEnabled = request.Enabled;
        await _db.SaveChangesAsync(cancellationToken);

        return Ok(new HeartRiskEmailPreferenceResponse(patient.HeartRiskEmailEnabled));
    }

    private static DateTimeOffset? ToUtcOffset(DateTime? value)
    {
        return value.HasValue
            ? new DateTimeOffset(
                DateTime.SpecifyKind(value.Value, DateTimeKind.Utc)
            )
            : null;
    }
}

