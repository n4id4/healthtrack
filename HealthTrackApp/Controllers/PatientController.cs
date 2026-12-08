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

        [Authorize(Roles = "Doctor")]
        public override IActionResult Get([FromQuery] PatientSearchObject search) => base.Get(search);

        [Authorize(Roles = "Doctor")]
        public override IActionResult GetById(string id) => base.GetById(id);

        [Authorize(Roles = "Doctor")]
        public override PatientModel Insert([FromBody] PatientInsertRequest request) => base.Insert(request);

        [Authorize(Roles = "Doctor")]
        public override PatientModel Update(string id, [FromBody] PatientUpdateRequest request) => base.Update(id, request);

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
