using Application.DTOs;
using Application.DTOs.Models;
using Application.SearchObjects;
using Application.Services.Base;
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

        [HttpGet("me/doctor-profile")]
        [Authorize(Roles = "Doctor")]
        public IActionResult GetMyDoctorProfile()
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            var doctor = _patientService.GetDoctorProfile(doctorId);
            return doctor == null ? NotFound() : Ok(doctor);
        }

        [HttpPut("me/doctor-profile")]
        [Authorize(Roles = "Doctor")]
        public IActionResult UpdateMyDoctorProfile(
            [FromBody] DoctorProfileUpdateRequest request)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            return Ok(_patientService.UpdateDoctorProfile(doctorId, request));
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

        [HttpPatch("{id}/Diagnosis/{diagnosisId}/status")]
        [Authorize(Roles = "Doctor")]
        public IActionResult SetDiagnosisStatus(string id, int diagnosisId, [FromBody] DiagnosisStatusRequest request)
        {
            _patientService.SetDiagnosisActive(id, diagnosisId, request.IsActive);
            return Ok(new { success = true });
        }

        [HttpGet("{id}/Appointment")]
        public IActionResult GetAppointments(string id)
        {
            var result = _patientService.GetAppointments(id);
            return Ok(result);
        }

        [HttpPost("{id}/Appointment")]
        [Authorize(Roles = "Doctor")]
        public IActionResult AddAppointment(string id, [FromBody] AppointmentInsertRequest request)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            _patientService.AddAppointment(id, doctorId, request);
            return Ok(new { success = true });
        }

        [HttpGet("{id}/Appointment/AvailableSlots")]
        [Authorize(Roles = "Doctor")]
        public IActionResult GetAvailableAppointmentSlots(string id, [FromQuery] DateTime date)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            var result = _patientService.GetAvailableAppointmentSlots(id, doctorId, date);
            return Ok(result);
        }

        [HttpGet("appointments/doctor")]
        [Authorize(Roles = "Doctor")]
        public IActionResult GetDoctorAppointments([FromQuery] DateTime from, [FromQuery] DateTime to)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }
            var result = _patientService.GetDoctorAppointments(doctorId, from, to);
            return Ok(result);
        }

        [HttpGet("appointments/doctors")]
        [Authorize(Roles = "Doctor,Patient")]
        public IActionResult GetDoctorsForAppointments()
        {
            var result = _patientService.GetDoctorsForAppointments();
            return Ok(result);
        }

        [HttpGet("appointments/free-slots")]
        [Authorize(Roles = "Doctor,Patient")]
        public IActionResult GetFreeSlots([FromQuery] string? doctorId, [FromQuery] DateTime date)
        {
            var role = User.FindFirstValue(ClaimTypes.Role);

            if (string.Equals(role, "Doctor", StringComparison.OrdinalIgnoreCase))
            {
                var currentDoctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
                if (string.IsNullOrWhiteSpace(currentDoctorId))
                {
                    return Unauthorized(new { message = "Doktor nije autentifikovan" });
                }

                var doctorSlots = _patientService.GetAvailableAppointmentSlotsForDoctor(currentDoctorId, date);
                return Ok(doctorSlots);
            }

            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return BadRequest(new { message = "DoctorId je obavezan za pacijenta" });
            }

            var result = _patientService.GetAvailableAppointmentSlotsForDoctor(doctorId, date);
            return Ok(result);
        }

        [HttpPost("appointments/book")]
        [Authorize(Roles = "Doctor,Patient")]
        public IActionResult BookAppointment([FromBody] AppointmentBookRequest request)
        {
            var role = User.FindFirstValue(ClaimTypes.Role);
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);

            if (string.IsNullOrWhiteSpace(userId))
            {
                return Unauthorized(new { message = "Korisnik nije autentifikovan" });
            }

            if (string.Equals(role, "Doctor", StringComparison.OrdinalIgnoreCase))
            {
                if (string.IsNullOrWhiteSpace(request.PatientId))
                {
                    return BadRequest(new { message = "PatientId je obavezan" });
                }

                _patientService.AddAppointment(
                    request.PatientId,
                    userId,
                    new AppointmentInsertRequest
                    {
                        AppointmentDate = request.AppointmentDate,
                        AppointmentType = request.AppointmentType,
                        Location = request.Location,
                        Notes = request.Notes,
                    });

                return Ok(new { success = true });
            }

            if (string.IsNullOrWhiteSpace(request.DoctorId))
            {
                return BadRequest(new { message = "DoctorId je obavezan" });
            }

            _patientService.AddAppointment(
                userId,
                request.DoctorId,
                new AppointmentInsertRequest
                {
                    AppointmentDate = request.AppointmentDate,
                    AppointmentType = request.AppointmentType,
                    Location = request.Location,
                    Notes = request.Notes,
                });

            return Ok(new { success = true });
        }

        [HttpDelete("appointments/doctor/{appointmentId}")]
        [Authorize(Roles = "Doctor")]
        public IActionResult CancelDoctorAppointment(int appointmentId)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            _patientService.CancelDoctorAppointment(doctorId, appointmentId);
            return Ok(new { success = true });
        }

        [HttpDelete("appointments/{appointmentId}")]
        [Authorize(Roles = "Patient")]
        public IActionResult CancelMyAppointment(int appointmentId)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            try
            {
                _patientService.CancelMyAppointment(patientId, appointmentId);
                return Ok(new { success = true });
            }
            catch (Exception exception)
            {
                return BadRequest(new { message = exception.Message });
            }
        }

        [HttpGet("me/notifications")]
        [Authorize(Roles = "Doctor")]
        public IActionResult GetMyNotifications([FromQuery] int take = 10)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            var result = _patientService.GetDoctorNotifications(doctorId, take);
            return Ok(result);
        }

        [HttpPatch("me/notifications/{notificationId}/read")]
        [Authorize(Roles = "Doctor")]
        public IActionResult MarkNotificationAsRead(int notificationId)
        {
            var doctorId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(doctorId))
            {
                return Unauthorized(new { message = "Doktor nije autentifikovan" });
            }

            _patientService.MarkDoctorNotificationAsRead(doctorId, notificationId);
            return Ok(new { success = true });
        }

        [HttpGet("me/patient-notifications")]
        [Authorize(Roles = "Patient")]
        public IActionResult GetMyPatientNotifications([FromQuery] int take = 50)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            return Ok(_patientService.GetPatientNotifications(patientId, take));
        }

        [HttpPatch("me/patient-notifications/{notificationId}/read")]
        [Authorize(Roles = "Patient")]
        public IActionResult MarkMyPatientNotificationAsRead(int notificationId)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            _patientService.MarkPatientNotificationAsRead(patientId, notificationId);
            return Ok(new { success = true });
        }
        [HttpDelete("me/patient-notifications/{notificationId}")]
        [Authorize(Roles = "Patient")]
        public IActionResult DeleteMyPatientNotification(int notificationId)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            _patientService.DeletePatientNotification(patientId, notificationId);
            return Ok(new { success = true });
        }
        [HttpGet("me/parameters/latest")]
        [Authorize(Roles = "Patient")]
        public IActionResult GetMyLatestParameterReadings()
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            var result = _patientService.GetLatestParameterReadings(patientId);
            return Ok(result);
        }

        [HttpGet("me/parameters/{parameterKey}")]
        [Authorize(Roles = "Patient")]
        public IActionResult GetMyParameterReadings(string parameterKey, [FromQuery] string? period = "week")
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            var normalizedPeriod = (period ?? "week").Trim().ToLowerInvariant();
            var days = normalizedPeriod switch
            {
                "all" => 0,
                "month" => 31,
                "year" => 366,
                _ => 7,
            };

            var result = _patientService.GetParameterReadings(patientId, parameterKey, days);
            return Ok(result);
        }

        [HttpGet("{patientId}/parameters/{parameterKey}")]
        [Authorize(Roles = "Doctor")]
        public IActionResult GetPatientParameterReadings(
            string patientId,
            string parameterKey,
            [FromQuery] string? period = "week")
        {
            var normalizedPeriod = (period ?? "week").Trim().ToLowerInvariant();
            var days = normalizedPeriod switch
            {
                "all" => 0,
                "month" => 31,
                "year" => 366,
                _ => 7,
            };

            return Ok(_patientService.GetParameterReadings(patientId, parameterKey, days));
        }

        [HttpPost("me/parameters/{parameterKey}")]
        [Authorize(Roles = "Patient")]
        public IActionResult AddMyParameterReading(string parameterKey, [FromBody] ParameterReadingInsertRequest request)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            _patientService.AddParameterReading(patientId, parameterKey, request);
            return Ok(new { success = true });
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

        [HttpPut("{id}/Therapy/{therapyId}")]
        [Authorize(Roles = "Doctor")]
        public IActionResult UpdateTherapy(string id, int therapyId, [FromBody] TherapyUpdateRequest request)
        {
            var result = _patientService.UpdateTherapy(id, therapyId, request);
            return Ok(result);
        }

        [HttpDelete("{id}/Therapy/{therapyId}")]
        [Authorize(Roles = "Doctor")]
        public IActionResult DeleteTherapy(string id, int therapyId)
        {
            _patientService.DeleteTherapy(id, therapyId);
            return Ok(new { success = true });
        }

        [HttpGet("me/therapies")]
        [Authorize(Roles = "Patient")]
        public IActionResult GetMyTherapies()
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            var result = _patientService.GetMyTherapies(patientId);
            return Ok(result);
        }

        [HttpGet("me/journal")]
        [Authorize(Roles = "Patient,Doctor")]
        public IActionResult GetMyJournal([FromQuery] DateTime? date)
        {
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(userId))
            {
                return Unauthorized(new { message = "Korisnik nije autentifikovan" });
            }

            return Ok(_patientService.GetJournalEntries(
                userId,
                date ?? DateTime.Now,
                User.IsInRole("Doctor")));
        }

        [HttpPost("me/journal")]
        [Authorize(Roles = "Patient,Doctor")]
        public IActionResult AddMyJournalEntry([FromBody] JournalEntryInsertRequest request)
        {
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(userId))
            {
                return Unauthorized(new { message = "Korisnik nije autentifikovan" });
            }

            return Ok(_patientService.AddJournalEntry(
                userId,
                request,
                User.IsInRole("Doctor")));
        }

        [HttpDelete("me/journal/{entryId}")]
        [Authorize(Roles = "Patient,Doctor")]
        public IActionResult DeleteMyJournalEntry(int entryId)
        {
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(userId))
            {
                return Unauthorized(new { message = "Korisnik nije autentifikovan" });
            }

            _patientService.DeleteJournalEntry(
                userId,
                entryId,
                User.IsInRole("Doctor"));
            return Ok(new { success = true });
        }

        [HttpPut("me/therapies/{therapyId}/reminder")]
        [Authorize(Roles = "Patient")]
        public IActionResult UpdateMyTherapyReminder(int therapyId, [FromBody] TherapyReminderRequest request)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            try
            {
                _patientService.UpdateMyTherapyReminder(patientId, therapyId, request);
            }
            catch (Exception ex) when (ex.Message.Contains("format") || ex.Message.Contains("not found"))
            {
                return BadRequest(new { message = ex.Message });
            }

            return Ok(new { success = true });
        }

        [HttpPost("me/therapies/{therapyId}/taken")]
        [Authorize(Roles = "Patient")]
        public IActionResult MarkMyTherapyTaken(int therapyId, [FromBody] TherapyTakenRequest request)
        {
            var patientId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(patientId))
            {
                return Unauthorized(new { message = "Pacijent nije autentifikovan" });
            }

            _patientService.MarkTherapyTaken(patientId, therapyId, request);
            return Ok(new { success = true });
        }
    }
}
