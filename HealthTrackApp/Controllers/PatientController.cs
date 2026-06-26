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
    }
}
