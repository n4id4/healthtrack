using System.Security.Claims;
using Application.DTOs;
using Application.Services.Patient;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace API.Controllers;

[ApiController]
[Route("api/appointment-analytics")]
[Authorize(Roles = "Doctor")]
public sealed class AppointmentAnalyticsController(IAppointmentAnalyticsService service) : ControllerBase
{
    /// <summary>Gets the authenticated doctor's appointments for analytics, including cancelled appointments.</summary>
    [HttpGet]
    [ProducesResponseType(typeof(AppointmentAnalyticsResponse), StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status404NotFound)]
    public async Task<ActionResult<AppointmentAnalyticsResponse>> Get(
        [FromQuery] DateTimeOffset? from, [FromQuery] DateTimeOffset? to, CancellationToken cancellationToken)
    {
        if (from is null || to is null || from >= to || to - from > TimeSpan.FromDays(367))
            return BadRequest(new { message = "Odaberite ispravan period do 367 dana." });
        var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
        if (string.IsNullOrWhiteSpace(doctorId)) return Unauthorized();
        var result = await service.GetAsync(doctorId, from.Value, to.Value, cancellationToken);
        return result is null ? NotFound() : Ok(result);
    }
}
