using API.Services;
using Application.DTOs;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using System.Security.Claims;

namespace API.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    [Authorize(Roles = "Doctor")]
    public class AppointmentRemindersController(AppointmentReminderService reminderService) : ControllerBase
    {
        [HttpPost("{appointmentId:int}")]
        public async Task<IActionResult> Send(
            int appointmentId,
            [FromBody] AppointmentReminderRequest request,
            CancellationToken cancellationToken)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
                return Unauthorized(new { message = "Doktor nije autentifikovan" });

            var status = await reminderService.SendAsync(doctorId, appointmentId, request, cancellationToken);
            return status switch
            {
                AppointmentReminderStatus.NotFound => NotFound(new { message = "Termin nije pronađen" }),
                AppointmentReminderStatus.EmailFailed => StatusCode(502, new
                {
                    message = "Obavijest je sačuvana, ali email nije mogao biti isporučen."
                }),
                AppointmentReminderStatus.Queued => Ok(new { success = true, message = "Obavijest je sačuvana, a e-mail čeka slanje." }),
                AppointmentReminderStatus.NoEmailAddress => Ok(new { success = true, message = "Obavijest je sačuvana, ali pacijent nema e-mail adresu." }),
                AppointmentReminderStatus.NotificationOnly => Ok(new { success = true, message = "Obavijest je sačuvana." }),
                AppointmentReminderStatus.Sent => Ok(new { success = true, message = "Obavijest je sačuvana i e-mail je prihvaćen od pružaoca usluge." }),
                _ => throw new InvalidOperationException($"Unexpected reminder status: {status}")
            };
        }
    }
}