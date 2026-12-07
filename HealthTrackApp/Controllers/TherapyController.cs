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
    public class TherapyController(ITherapyService therapyService) : ControllerBase
    {
        [HttpPost("patients/{patientId}")]
        public IActionResult AddTherapy(string patientId, [FromBody] TherapyInsertRequest request)
        {
            therapyService.AddTherapy(patientId, request);
            return Ok(new { success = true });
        }

        [HttpGet("patients/{patientId}")]
        public IActionResult GetTherapies(string patientId)
        {
            return Ok(therapyService.GetTherapies(patientId));
        }

        [HttpPut("patients/{patientId}/{therapyId:int}")]
        [Authorize(Roles = "Doctor")]
        public IActionResult UpdateTherapy(string patientId, int therapyId, [FromBody] TherapyUpdateRequest request)
        {
            return Ok(therapyService.UpdateTherapy(patientId, therapyId, request));
        }

        [HttpDelete("patients/{patientId}/{therapyId:int}")]
        [Authorize(Roles = "Doctor")]
        public IActionResult DeleteTherapy(string patientId, int therapyId)
        {
            therapyService.DeleteTherapy(patientId, therapyId);
            return Ok(new { success = true });
        }

        [HttpGet("me")]
        [Authorize(Roles = "Patient")]
        public IActionResult GetMyTherapies()
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            return Ok(therapyService.GetMyTherapies(patientId));
        }

        [HttpPut("me/{therapyId:int}/reminder")]
        [Authorize(Roles = "Patient")]
        public IActionResult UpdateMyTherapyReminder(int therapyId, [FromBody] TherapyReminderRequest request)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            try
            {
                therapyService.UpdateMyTherapyReminder(patientId, therapyId, request);
            }
            catch (Exception ex) when (ex.Message.Contains("format") || ex.Message.Contains("not found"))
            {
                return BadRequest(new { message = ex.Message });
            }

            return Ok(new { success = true });
        }

        [HttpPost("me/{therapyId:int}/taken")]
        [Authorize(Roles = "Patient")]
        public IActionResult MarkMyTherapyTaken(int therapyId, [FromBody] TherapyTakenRequest request)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            therapyService.MarkTherapyTaken(patientId, therapyId, request);
            return Ok(new { success = true });
        }
    }
}
