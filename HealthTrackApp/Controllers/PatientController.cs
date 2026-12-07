using Application.DTOs;
using Application.DTOs.Models;
using Application.SearchObjects;
using Application.Services.Patient;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using System.Security.Claims;

namespace API.Controllers
{
    public class PatientController : BaseCRUDController<PatientModel, PatientSearchObject, PatientInsertRequest, PatientUpdateRequest, string>

    {
        private readonly IPatientService _patientService;

        public PatientController(IPatientService service) : base(service)
        {
            _patientService = service;
        }

        [HttpGet("me/profile")]
        [Authorize(Roles = "Patient")]
        public IActionResult GetMyProfile()
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            var patient = _patientService.GetPatientProfile(patientId);
            return patient == null ? NotFound() : Ok(patient);
        }

        [HttpPut("me/profile")]
        [Authorize(Roles = "Patient")]
        public IActionResult UpdateMyProfile([FromBody] PatientUpdateRequest request)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            var patient = _patientService.GetPatientProfile(patientId);
            if (patient == null)
            {
                return NotFound();
            }

            request.IsActive = patient.IsActive;
            return Ok(_patientService.Update(patientId, request));
        }

    }
}
