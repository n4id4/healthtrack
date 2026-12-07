using System.Security.Claims;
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
        [HttpGet("doctor")]
        [Authorize(Roles = "Doctor")]
        public IActionResult GetMyNotifications([FromQuery] int take = 10)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            var result = notificationService.GetDoctorNotifications(doctorId, take);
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
        public IActionResult GetMyPatientNotifications([FromQuery] int take = 50)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            return Ok(notificationService.GetPatientNotifications(patientId, take));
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
