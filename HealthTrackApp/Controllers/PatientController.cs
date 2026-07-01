using Application.DTOs;
using Application.DTOs.Models;
using Application.SearchObjects;
using Application.Services.Base;
using Application.Services.Patient;
using Microsoft.AspNetCore.Mvc;

namespace API.Controllers
{
    public class PatientController : BaseCRUDController<PatientModel, PatientSearchObject, PatientInsertRequest, PatientUpdateRequest, string>

    {
        private readonly IPatientService _patientService;

        public PatientController(IPatientService service) : base(service)
        {
            _patientService = service;
        }

        [HttpPost("{id}/Diagnosis")]
        public IActionResult AddDiagnosis(string id, [FromBody] DiagnosisInsertRequest request)
        {
            _patientService.AddDiagnosis(id, request);
            return Ok(new { success = true });
        }

        [HttpGet("{id}/Diagnosis")]
        public IActionResult GetDiagnoses(string id)
        {
            var result = _patientService.GetDiagnoses(id);
            return Ok(result);
        }

        [HttpPost("{id}/Therapy")]
        public IActionResult AddTherapy(string id, [FromBody] TherapyInsertRequest request)
        {
            _patientService.AddTherapy(id, request);
            return Ok(new { success = true });
        }

        [HttpGet("{id}/Therapy")]
        public IActionResult GetTherapies(string id)
        {
            var result = _patientService.GetTherapies(id);
            return Ok(result);
        }
    }
}
