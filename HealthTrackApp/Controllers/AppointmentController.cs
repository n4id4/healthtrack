using System.Security.Claims;
using System.ComponentModel.DataAnnotations;
using Application.DTOs;
using Application.Services.Patient;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    [Authorize]
    public class AppointmentController(IAppointmentService appointmentService) : ControllerBase
    {
        [HttpGet("patients/{patientId}")]
        [Authorize(Roles = "Doctor,Patient")]
        public IActionResult GetAppointments(string patientId,
            [FromQuery, Range(0, int.MaxValue)] int page = 0,
            [FromQuery, Range(1, 100)] int pageSize = 100)
        {
            if (!PatientAccess.CanRead(User, patientId))
                return Forbid();

            return Ok(appointmentService.GetAppointments(patientId, page, pageSize));
        }

        [HttpPost("patients/{patientId}")]
        [Authorize(Roles = "Doctor")]
        public IActionResult AddAppointment(string patientId, [FromBody] AppointmentInsertRequest request)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
                return Unauthorized(new { message = "Doktor nije autentifikovan" });

            appointmentService.AddAppointment(patientId, doctorId, request);
            return Ok(new { success = true });
        }

        [HttpGet("patients/{patientId}/available-slots")]
        [Authorize(Roles = "Doctor")]
        public IActionResult GetAvailableAppointmentSlots(string patientId, [FromQuery] DateTime date)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
                return Unauthorized(new { message = "Doktor nije autentifikovan" });

            return Ok(appointmentService.GetAvailableAppointmentSlots(patientId, doctorId, date));
        }

        [HttpGet("doctor")]
        [Authorize(Roles = "Doctor")]
        public IActionResult GetDoctorAppointments([FromQuery] DateTime from, [FromQuery] DateTime to,
            [FromQuery, Range(0, int.MaxValue)] int page = 0,
            [FromQuery, Range(1, 100)] int pageSize = 100)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
                return Unauthorized(new { message = "Doktor nije autentifikovan" });

            return Ok(appointmentService.GetDoctorAppointments(doctorId, from, to, page, pageSize));
        }

        [HttpGet("doctors")]
        [Authorize(Roles = "Doctor,Patient")]
        public IActionResult GetDoctorsForAppointments(
            [FromQuery, Range(0, int.MaxValue)] int page = 0,
            [FromQuery, Range(1, 100)] int pageSize = 100)
        {
            return Ok(appointmentService.GetDoctorsForAppointments(page, pageSize));
        }

        [HttpGet("free-slots")]
        [Authorize(Roles = "Doctor,Patient")]
        public IActionResult GetFreeSlots([FromQuery] string? doctorId, [FromQuery] DateTime date)
        {
            var role = User.FindFirstValue(ClaimTypes.Role);
            if (string.Equals(role, "Doctor", StringComparison.OrdinalIgnoreCase))
            {
                var currentDoctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
                if (string.IsNullOrWhiteSpace(currentDoctorId))
                    return Unauthorized(new { message = "Doktor nije autentifikovan" });

                return Ok(appointmentService.GetAvailableAppointmentSlotsForDoctor(currentDoctorId, date));
            }

            if (string.IsNullOrWhiteSpace(doctorId))
                return BadRequest(new { message = "DoctorId je obavezan za pacijenta" });

            return Ok(appointmentService.GetAvailableAppointmentSlotsForDoctor(doctorId, date));
        }

        [HttpPost("book")]
        [Authorize(Roles = "Doctor,Patient")]
        public IActionResult BookAppointment([FromBody] AppointmentBookRequest request)
        {
            var role = User.FindFirstValue(ClaimTypes.Role);
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(userId))
                return Unauthorized(new { message = "Korisnik nije autentifikovan" });

            try
            {
                appointmentService.BookAppointment(userId, role ?? string.Empty, request);
                return Ok(new { success = true });
            }
            catch (ArgumentException exception)
            {
                return BadRequest(new { message = exception.Message });
            }
        }

        [HttpDelete("doctor/{appointmentId:int}")]
        [Authorize(Roles = "Doctor")]
        public IActionResult CancelDoctorAppointment(int appointmentId)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
                return Unauthorized(new { message = "Doktor nije autentifikovan" });

            appointmentService.CancelDoctorAppointment(doctorId, appointmentId);
            return Ok(new { success = true });
        }

        [HttpDelete("{appointmentId:int}")]
        [Authorize(Roles = "Patient")]
        public IActionResult CancelMyAppointment(int appointmentId)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });

            try
            {
                appointmentService.CancelMyAppointment(patientId, appointmentId);
                return Ok(new { success = true });
            }
            catch (Exception exception)
            {
                return BadRequest(new { message = exception.Message });
            }
        }
    }
}
