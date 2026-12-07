using System.Security.Claims;
using Application.DTOs;
using Application.Services.Patient;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    [Authorize(Roles = "Doctor")]
    public class DoctorController(IDoctorProfileService doctorProfileService) : ControllerBase
    {
        [HttpGet("me/profile")]
        public IActionResult GetMyDoctorProfile()
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            var doctor = doctorProfileService.GetDoctorProfile(doctorId);
            return doctor == null ? NotFound() : Ok(doctor);
        }

        [HttpPut("me/profile")]
        public IActionResult UpdateMyDoctorProfile([FromBody] DoctorProfileUpdateRequest request)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            return Ok(doctorProfileService.UpdateDoctorProfile(doctorId, request));
        }
    }
}
