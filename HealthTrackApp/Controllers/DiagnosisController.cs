using Application.DTOs;
using Application.Services.Patient;
using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    [Authorize]
    public class DiagnosisController(IDiagnosisService diagnosisService) : ControllerBase
    {
        [HttpPost("patients/{patientId}")]
        [Authorize(Roles = "Doctor")]
        public IActionResult AddDiagnosis(string patientId, [FromBody] DiagnosisInsertRequest request)
        {
            diagnosisService.AddDiagnosis(patientId, request);
            return Ok(new { success = true });
        }

        [HttpGet("patients/{patientId}")]
        [Authorize(Roles = "Doctor,Patient")]
        public IActionResult GetDiagnoses(string patientId,
            [FromQuery, Range(0, int.MaxValue)] int page = 0,
            [FromQuery, Range(1, 100)] int pageSize = 100)
        {
            if (!PatientAccess.CanRead(User, patientId))
                return Forbid();

            return Ok(diagnosisService.GetDiagnoses(patientId, page, pageSize));
        }

        [HttpPatch("patients/{patientId}/{diagnosisId:int}/status")]
        [Authorize(Roles = "Doctor")]
        public IActionResult SetDiagnosisStatus(string patientId, int diagnosisId, [FromBody] DiagnosisStatusRequest request)
        {
            diagnosisService.SetDiagnosisActive(patientId, diagnosisId, request.IsActive);
            return Ok(new { success = true });
        }
    }
}
