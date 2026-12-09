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
    [Authorize(Roles = "Patient,Doctor")]
    public class JournalController(IJournalService journalService) : ControllerBase
    {
        [HttpGet("me")]
        public IActionResult GetMyJournal([FromQuery] DateTime? date,
            [FromQuery, Range(0, int.MaxValue)] int page = 0,
            [FromQuery, Range(1, 100)] int pageSize = 100)
        {
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(userId))
            {
                return Unauthorized(new { message = "Korisnik nije autentifikovan" });
            }

            return Ok(journalService.GetJournalEntries(
                userId,
                date ?? DateTime.Now,
                User.IsInRole("Doctor"), page, pageSize));
        }

        [HttpPost("me")]
        public IActionResult AddMyJournalEntry([FromBody] JournalEntryInsertRequest request)
        {
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(userId))
            {
                return Unauthorized(new { message = "Korisnik nije autentifikovan" });
            }

            return Ok(journalService.AddJournalEntry(
                userId,
                request,
                User.IsInRole("Doctor")));
        }

        [HttpDelete("me/{entryId}")]
        public IActionResult DeleteMyJournalEntry(int entryId)
        {
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            if (string.IsNullOrWhiteSpace(userId))
            {
                return Unauthorized(new { message = "Korisnik nije autentifikovan" });
            }

            journalService.DeleteJournalEntry(
                userId,
                entryId,
                User.IsInRole("Doctor"));
            return Ok(new { success = true });
        }
    }
}
