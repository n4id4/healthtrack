using Application.DTOs;
using Application.DTOs.Auth;
using Application.DTOs.Models;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using System.Security.Claims;
using System.ComponentModel.DataAnnotations;

namespace API.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    [Authorize(Roles = "Admin")]
    public class AdminController : ControllerBase
    {
        private static readonly string[] SupportedRoles = { "Admin", "Doctor", "Patient" };

        private readonly UserManager<User> _userManager;
        private readonly RoleManager<IdentityRole> _roleManager;
        private readonly ILogger<AdminController> _logger;
        private readonly ApplicationDbContext _db;

        public AdminController(
            UserManager<User> userManager,
            RoleManager<IdentityRole> roleManager,
            ILogger<AdminController> logger,
            ApplicationDbContext db)
        {
            _userManager = userManager;
            _roleManager = roleManager;
            _logger = logger;
            _db = db;
        }

        [HttpGet("users")]
        public async Task<ActionResult<PagedResult<AdminUserModel>>> GetUsers(
            [FromQuery] string? role,
            [FromQuery] string? search,
            [FromQuery] bool? isActive,
            [FromQuery, Range(0, int.MaxValue)] int page = 0,
            [FromQuery, Range(1, 100)] int pageSize = 100,
            CancellationToken cancellationToken = default)
        {
            var query = _userManager.Users.AsNoTracking();

            if (isActive.HasValue)
                query = query.Where(u => u.IsActive == isActive.Value);

            if (!string.IsNullOrWhiteSpace(search))
            {
                var term = search.Trim().ToLower();
                query = query.Where(u =>
                    u.FirstName.ToLower().Contains(term) ||
                    u.LastName.ToLower().Contains(term) ||
                    (u.Email != null && u.Email.ToLower().Contains(term)));
            }

            if (!string.IsNullOrWhiteSpace(role))
            {
                var normalizedRole = role.Trim().ToUpperInvariant();
                query = query.Where(user =>
                    _db.UserRoles.Any(userRole => userRole.UserId == user.Id &&
                        _db.Roles.Any(r => r.Id == userRole.RoleId && r.NormalizedName == normalizedRole)));
            }

            var totalCount = await query.CountAsync(cancellationToken);
            var offset = (long)page * pageSize;
            if (offset >= totalCount)
                return Ok(new PagedResult<AdminUserModel> { TotalCount = totalCount });

            var users = await query
                .OrderBy(u => u.LastName)
                .ThenBy(u => u.FirstName)
                .ThenBy(u => u.Id)
                .Skip((int)offset)
                .Take(pageSize)
                .ToListAsync(cancellationToken);

            var result = new List<AdminUserModel>();
            foreach (var user in users)
            {
                var model = await ToModel(user);
                result.Add(model);
            }

            return Ok(new PagedResult<AdminUserModel> { TotalCount = totalCount, ResultList = result });
        }

        [HttpGet("users/{id}")]
        public async Task<ActionResult<AdminUserModel>> GetUser(string id)
        {
            var user = await _userManager.FindByIdAsync(id);
            if (user == null)
                return NotFound(new { message = "Korisnik nije pronađen" });

            return Ok(await ToModel(user));
        }

        [HttpPost("users")]
        public async Task<ActionResult<AdminUserModel>> CreateUser([FromBody] RegisterDto request)
        {
            if (!ModelState.IsValid)
                return BadRequest(ModelState);

            var role = SupportedRoles.FirstOrDefault(r =>
                r.Equals(request.Role, StringComparison.OrdinalIgnoreCase));
            if (role == null)
            {
                return BadRequest(new
                {
                    message = "Nepoznata uloga. Dostupne uloge: Admin, Doctor, Patient"
                });
            }

            User user = role switch
            {
                "Patient" => new Patient
                {
                    Gender = request.Gender ?? string.Empty,
                    EmergencyContact = request.EmergencyContact,
                    BloodType = request.BloodType
                },
                "Doctor" => new Doctor
                {
                    Specialization = request.Specialization ?? string.Empty,
                    Department = request.Department ?? string.Empty
                },
                _ => new User()
            };

            user.UserName = request.Email;
            user.Email = request.Email;
            user.FirstName = request.FirstName.Trim();
            user.LastName = request.LastName.Trim();
            user.DateOfBirth = request.DateOfBirth;
            user.Address = request.Address;
            user.PhoneNumber = request.PhoneNumber;
            user.IsActive = true;

            var created = await _userManager.CreateAsync(user, request.Password);
            if (!created.Succeeded)
                return BadRequest(new { errors = created.Errors.Select(e => e.Description) });

            if (!await _roleManager.RoleExistsAsync(role))
                await _roleManager.CreateAsync(new IdentityRole(role));
            await _userManager.AddToRoleAsync(user, role);

            _logger.LogInformation(
                "Admin {AdminId} created account {UserId} with role {Role}.",
                CurrentUserId, user.Id, role);

            return Ok(await ToModel(user));
        }

        [HttpPut("users/{id}")]
        public async Task<ActionResult<AdminUserModel>> UpdateUser(
            string id,
            [FromBody] AdminUserUpdateRequest request)
        {
            if (!ModelState.IsValid)
                return BadRequest(ModelState);

            var user = await _userManager.FindByIdAsync(id);
            if (user == null)
                return NotFound(new { message = "Korisnik nije pronađen" });

            if (!request.IsActive && id == CurrentUserId)
            {
                return BadRequest(new { message = "Ne možete deaktivirati vlastiti nalog." });
            }

            user.FirstName = request.FirstName.Trim();
            user.LastName = request.LastName.Trim();
            user.DateOfBirth = request.DateOfBirth;
            user.Address = request.Address;
            user.PhoneNumber = request.PhoneNumber;
            user.IsActive = request.IsActive;
            user.UpdatedAt = DateTime.UtcNow;

            switch (user)
            {
                case Patient patient:
                    patient.Gender = request.Gender ?? patient.Gender;
                    patient.EmergencyContact = request.EmergencyContact;
                    patient.BloodType = request.BloodType;
                    break;
                case Doctor doctor:
                    doctor.Specialization = request.Specialization ?? doctor.Specialization;
                    doctor.Department = request.Department ?? doctor.Department;
                    break;
            }

            var updated = await _userManager.UpdateAsync(user);
            if (!updated.Succeeded)
                return BadRequest(new { errors = updated.Errors.Select(e => e.Description) });

            if (!string.IsNullOrWhiteSpace(request.NewPassword))
            {
                var token = await _userManager.GeneratePasswordResetTokenAsync(user);
                var reset = await _userManager.ResetPasswordAsync(user, token, request.NewPassword);
                if (!reset.Succeeded)
                    return BadRequest(new { errors = reset.Errors.Select(e => e.Description) });
            }

            return Ok(await ToModel(user));
        }

        // Nalog se deaktivira, a ne briše fizički, da medicinski podaci ostanu sačuvani.
        [HttpDelete("users/{id}")]
        public async Task<IActionResult> DeleteUser(string id)
        {
            if (id == CurrentUserId)
                return BadRequest(new { message = "Ne možete obrisati vlastiti nalog." });

            var user = await _userManager.FindByIdAsync(id);
            if (user == null)
                return NotFound(new { message = "Korisnik nije pronađen" });

            user.IsActive = false;
            user.UpdatedAt = DateTime.UtcNow;
            var result = await _userManager.UpdateAsync(user);
            if (!result.Succeeded)
                return BadRequest(new { errors = result.Errors.Select(e => e.Description) });

            _logger.LogInformation(
                "Admin {AdminId} deactivated account {UserId}.", CurrentUserId, user.Id);

            return NoContent();
        }

        private string? CurrentUserId => User.FindFirstValue(ClaimTypes.NameIdentifier);

        private async Task<AdminUserModel> ToModel(User user)
        {
            var roles = await _userManager.GetRolesAsync(user);
            var model = new AdminUserModel
            {
                Id = user.Id,
                Email = user.Email ?? string.Empty,
                FirstName = user.FirstName,
                LastName = user.LastName,
                Role = roles.FirstOrDefault() ?? string.Empty,
                DateOfBirth = user.DateOfBirth,
                Address = user.Address,
                PhoneNumber = user.PhoneNumber,
                IsActive = user.IsActive,
                CreatedAt = user.CreatedAt
            };

            if (user is Patient patient)
            {
                model.Gender = patient.Gender;
                model.EmergencyContact = patient.EmergencyContact;
                model.BloodType = patient.BloodType;
            }
            else if (user is Doctor doctor)
            {
                model.Specialization = doctor.Specialization;
                model.Department = doctor.Department;
            }

            return model;
        }
    }
}
