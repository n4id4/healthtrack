using System.Security.Claims;
using System.ComponentModel.DataAnnotations;
using API.DTOs;
using Application.Services.Patient;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    [Authorize]
    public class NotificationController(INotificationService notificationService) : ControllerBase
    {
        /// <summary>Gets the patient's in-app notification preference.</summary>
        [HttpGet("patient/preference")]
        [Authorize(Roles = "Patient")]
        [ProducesResponseType(typeof(NotificationPreferenceResponse), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<ActionResult<NotificationPreferenceResponse>> GetPatientPreference(CancellationToken cancellationToken)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId)) return Unauthorized();
            var enabled = await notificationService.GetPatientPreferenceAsync(patientId, cancellationToken);
            return enabled.HasValue ? Ok(new NotificationPreferenceResponse(enabled.Value)) : NotFound();
        }

        /// <summary>Updates the patient's preference for new in-app notifications.</summary>
        [HttpPut("patient/preference")]
        [Authorize(Roles = "Patient")]
        [ProducesResponseType(typeof(NotificationPreferenceResponse), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<ActionResult<NotificationPreferenceResponse>> SetPatientPreference(
            [FromBody] UpdateNotificationPreferenceRequest request, CancellationToken cancellationToken)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId)) return Unauthorized();
            var enabled = await notificationService.SetPatientPreferenceAsync(patientId, request.Enabled, cancellationToken);
            return enabled.HasValue ? Ok(new NotificationPreferenceResponse(enabled.Value)) : NotFound();
        }

        [HttpGet("doctor")]
        [Authorize(Roles = "Doctor")]
        public IActionResult GetMyNotifications(
            [FromQuery, Range(0, int.MaxValue)] int page = 0,
            [FromQuery, Range(1, 100)] int pageSize = 10)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            var result = notificationService.GetDoctorNotifications(doctorId, page, pageSize);
            return Ok(result);
        }

        [HttpPatch("doctor/{notificationId}/read")]
        [Authorize(Roles = "Doctor")]
        public IActionResult MarkNotificationAsRead(int notificationId)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            notificationService.MarkDoctorNotificationAsRead(doctorId, notificationId);
            return Ok(new { success = true });
        }

        [HttpGet("patient")]
        [Authorize(Roles = "Patient")]
        public IActionResult GetMyPatientNotifications(
            [FromQuery, Range(0, int.MaxValue)] int page = 0,
            [FromQuery, Range(1, 100)] int pageSize = 50)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            return Ok(notificationService.GetPatientNotifications(patientId, page, pageSize));
        }

        [HttpPatch("patient/{notificationId}/read")]
        [Authorize(Roles = "Patient")]
        public IActionResult MarkMyPatientNotificationAsRead(int notificationId)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            notificationService.MarkPatientNotificationAsRead(patientId, notificationId);
            return Ok(new { success = true });
        }

        [HttpDelete("patient/{notificationId}")]
        [Authorize(Roles = "Patient")]
        public IActionResult DeleteMyPatientNotification(int notificationId)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            notificationService.DeletePatientNotification(patientId, notificationId);
            return Ok(new { success = true });
        }
    }
}
