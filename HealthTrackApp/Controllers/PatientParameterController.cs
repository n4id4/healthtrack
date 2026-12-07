using System.Security.Claims;
using Application.DTOs;
using Application.Services.Patient;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    [Authorize]
    public class PatientParameterController(IPatientParameterService patientParameterService) : ControllerBase
    {
        [HttpGet("me/latest")]
        [Authorize(Roles = "Patient")]
        public IActionResult GetMyLatestParameterReadings()
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            var result = patientParameterService.GetLatestParameterReadings(patientId);
            return Ok(result);
        }

        [HttpGet("me/{parameterKey}")]
        [Authorize(Roles = "Patient")]
        public IActionResult GetMyParameterReadings(string parameterKey, [FromQuery] string? period = "week")
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            var result = patientParameterService.GetParameterReadings(patientId, parameterKey, period);
            return Ok(result);
        }

        [HttpGet("patients/{patientId}/{parameterKey}")]
        [Authorize(Roles = "Doctor")]
        public IActionResult GetPatientParameterReadings(
            string patientId,
            string parameterKey,
            [FromQuery] string? period = "week")
        {
            return Ok(patientParameterService.GetParameterReadings(patientId, parameterKey, period));
        }

        [HttpPost("me/{parameterKey}")]
        [Authorize(Roles = "Patient")]
        public IActionResult AddMyParameterReading(string parameterKey, [FromBody] ParameterReadingInsertRequest request)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            patientParameterService.AddParameterReading(patientId, parameterKey, request);
            return Ok(new { success = true });
        }
    }
}
