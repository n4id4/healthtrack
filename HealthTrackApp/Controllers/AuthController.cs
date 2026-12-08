using Application.DTOs.Auth;
using API.Services;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Globalization;
using System.Net;

namespace API.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class AuthController : ControllerBase
    {
        private readonly UserManager<User> _userManager;
        private readonly SignInManager<User> _signInManager;
        private readonly RoleManager<IdentityRole> _roleManager;
        private readonly IConfiguration _configuration;
        private readonly IWebHostEnvironment _environment;
        private readonly IEmailSender _emailSender;
        private readonly ILogger<AuthController> _logger;
        private readonly ApplicationDbContext _db;
        private readonly TokenRevocationService _tokenRevocation;
        private const string PasswordResetTokenProvider = "HealthTrack";
        private const string PasswordResetTokenName = "EmailPasswordReset";

        public AuthController(
            UserManager<User> userManager,
            SignInManager<User> signInManager,
            RoleManager<IdentityRole> roleManager,
            IConfiguration configuration,
            IWebHostEnvironment environment,
            IEmailSender emailSender,
            ILogger<AuthController> logger,
            ApplicationDbContext db,
            TokenRevocationService tokenRevocation)
        {
            _userManager = userManager;
            _signInManager = signInManager;
            _roleManager = roleManager;
            _configuration = configuration;
            _environment = environment;
            _emailSender = emailSender;
            _logger = logger;
            _db = db;
            _tokenRevocation = tokenRevocation;
        }

        [HttpPost("register")]
        public async Task<IActionResult> Register([FromBody] RegisterPatientRequest model, CancellationToken cancellationToken)
        {
            if (!ModelState.IsValid)
                return BadRequest(ModelState);

            if (model.AdditionalFields is { Count: > 0 })
            {
                return BadRequest(new { message = "Registracija je dostupna samo za pacijente i ne prihvata ulogu." });
            }
            const string role = "Patient";
            if (!await _roleManager.RoleExistsAsync(role))
            {
                var roleResult = await _roleManager.CreateAsync(new IdentityRole(role));
                if (!roleResult.Succeeded && !await _roleManager.RoleExistsAsync(role))
                {
                    _logger.LogError("Patient role creation failed: {Errors}",
                        string.Join("; ", roleResult.Errors.Select(error => error.Code)));
                    return StatusCode(500, new { message = "Registracija trenutno nije dostupna." });
                }
            }

            var user = new Patient
            {
                UserName = model.Email,
                Email = model.Email,
                FirstName = model.FirstName,
                LastName = model.LastName,
                DateOfBirth = model.DateOfBirth,
                Address = model.Address,
                PhoneNumber = model.PhoneNumber,
                Gender = model.Gender ?? string.Empty,
                EmergencyContact = model.EmergencyContact,
                BloodType = model.BloodType
            };

            await using var transaction = await _db.Database.BeginTransactionAsync(cancellationToken);
            var result = await _userManager.CreateAsync(user, model.Password);

            if (!result.Succeeded)
            {
                _logger.LogWarning(
                    "Account creation failed. Identity errors: {Errors}",
                    string.Join("; ", result.Errors.Select(error => error.Code)));
                return BadRequest(new { Errors = result.Errors.Select(e => e.Description) });
            }

            result = await _userManager.AddToRoleAsync(user, role);
            if (!result.Succeeded)
            {
                _logger.LogError("Patient role assignment failed: {Errors}",
                    string.Join("; ", result.Errors.Select(error => error.Code)));
                return StatusCode(500, new { message = "Registracija trenutno nije dostupna." });
            }
            await transaction.CommitAsync(cancellationToken);

            _logger.LogInformation("Account {UserId} was successfully created with role {Role}.", user.Id, role);

            try
            {
                var safeName = WebUtility.HtmlEncode(user.FirstName);
                await _emailSender.SendEmailAsync(
                    user.Email!,
                    "Dobro došli u HealthTrack / Welcome to HealthTrack",
                    $"Zdravo {user.FirstName}, dobro došli u HealthTrack. Vaš račun je uspješno kreiran.",
                    $"<p>Zdravo {safeName}, dobro došli u HealthTrack.</p>" +
                    "<p>Vaš račun je uspješno kreiran. / Your account has been created successfully.</p>",
                    CancellationToken.None);
            }
            catch (Exception exception) when (
                exception is EmailDeliveryException or InvalidOperationException)
            {
                _logger.LogWarning(
                    exception,
                    "Welcome email could not be sent for user {UserId}.",
                    user.Id);
            }

            // Generi�i token i vrati odgovor
            var token = await GenerateJwtToken(user);
            var roles = await _userManager.GetRolesAsync(user);
            var expiresAt = DateTime.UtcNow.AddMinutes(Convert.ToDouble(_configuration["JwtSettings:ExpirationMinutes"]));

            return Ok(new AuthResponseDto
            {
                Token = token,
                UserId = user.Id,
                Email = user.Email!,
                FirstName = user.FirstName,
                LastName = user.LastName,
                Role = roles.FirstOrDefault() ?? role,
                Specialization = await ResolveDoctorSpecialization(user),
                ExpiresAt = expiresAt
            });
        }

        [HttpPost("login")]
        public async Task<IActionResult> Login([FromBody] LoginDto model)
        {
            if (!ModelState.IsValid)
                return BadRequest(ModelState);

            var user = await _userManager.FindByEmailAsync(model.Email);
            if (user == null)
            {
                _logger.LogWarning("Login failed because no account matched the submitted email.");
                return Unauthorized(new { Message = "Neispravni kredencijali" });
            }

            if (!user.IsActive)
            {
                _logger.LogWarning("Login rejected because account {UserId} is deactivated.", user.Id);
                return Unauthorized(new { Message = "Nalog je deaktiviran. Obratite se administratoru." });
            }

            var result = await _signInManager.CheckPasswordSignInAsync(user, model.Password, false);

            if (!result.Succeeded)
            {
                _logger.LogWarning(
                    "Login failed for user {UserId}. PasswordRejected={PasswordRejected}, " +
                    "LockedOut={LockedOut}, NotAllowed={NotAllowed}, RequiresTwoFactor={RequiresTwoFactor}.",
                    user.Id,
                    result.IsNotAllowed || (!result.IsLockedOut && !result.RequiresTwoFactor),
                    result.IsLockedOut,
                    result.IsNotAllowed,
                    result.RequiresTwoFactor);
                return Unauthorized(new { Message = "Neispravni kredencijali" });
            }

            // Legacy korisnici mogu imati UserType=Patient/Doctor ali bez role zapisa.
            // U tom slučaju role-based Authorize vraća 403 jer JWT nema role claim.
            await EnsureUserRoleAssignment(user);

            var token = await GenerateJwtToken(user);
            var roles = await _userManager.GetRolesAsync(user);
            var expiresAt = DateTime.UtcNow.AddMinutes(Convert.ToDouble(_configuration["JwtSettings:ExpirationMinutes"]));

            return Ok(new AuthResponseDto
            {
                Token = token,
                UserId = user.Id,
                Email = user.Email!,
                FirstName = user.FirstName,
                LastName = user.LastName,
                Role = roles.FirstOrDefault() ?? "Patient",
                Specialization = await ResolveDoctorSpecialization(user),
                ExpiresAt = expiresAt
            });
        }

        [HttpGet("me")]
        [Authorize]
        public async Task<ActionResult<AuthResponseDto>> GetCurrentUser()
        {
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);

            if (string.IsNullOrEmpty(userId))
                return Unauthorized(new { Message = "Korisnik nije autentifikovan" });

            var user = await _userManager.FindByIdAsync(userId);

            if (user == null)
                return NotFound(new { Message = "Korisnik nije prona?en" });

            var roles = await _userManager.GetRolesAsync(user);

            return Ok(new AuthResponseDto
            {
                Token = string.Empty, // Token nije potreban jer korisnik vec ima token
                UserId = user.Id,
                Email = user.Email!,
                FirstName = user.FirstName,
                LastName = user.LastName,
                Role = roles.FirstOrDefault() ?? "Patient",
                Specialization = await ResolveDoctorSpecialization(user),
                ExpiresAt = DateTime.MinValue
            });
        }

        [HttpPost("logout")]
        [Authorize]
        public async Task<IActionResult> Logout(CancellationToken cancellationToken)
        {
            if (!await _tokenRevocation.RevokeAsync(User, cancellationToken))
                return Unauthorized(new { Message = "Nije moguće potvrditi identitet prijave." });

            return Ok(new { Message = "Uspješno ste se odjavili." });
        }

        [HttpPost("change-password")]
        [Authorize]
        public async Task<IActionResult> ChangePassword([FromBody] ChangePasswordRequestDto model)
        {
            if (!ModelState.IsValid || string.IsNullOrWhiteSpace(model.CurrentPassword) ||
                string.IsNullOrWhiteSpace(model.NewPassword))
            {
                return BadRequest(new { Message = "Popunite sva polja za promjenu lozinke." });
            }

            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            var user = userId == null ? null : await _userManager.FindByIdAsync(userId);
            if (user == null)
            {
                return Unauthorized(new { Message = "Korisnik nije autentifikovan." });
            }

            var result = await _userManager.ChangePasswordAsync(
                user,
                model.CurrentPassword,
                model.NewPassword);

            if (!result.Succeeded)
            {
                return BadRequest(new { Errors = result.Errors.Select(error => error.Description) });
            }

            return Ok(new { Message = "Lozinka je uspješno promijenjena." });
        }

        [HttpPost("change-password/request-code")]
        [Authorize]
        [EnableRateLimiting("PasswordReset")]
        public async Task<IActionResult> RequestPasswordChangeCode()
        {
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            var user = userId == null ? null : await _userManager.FindByIdAsync(userId);
            if (user?.Email is null)
            {
                return Unauthorized(new { Message = "Korisnik nije autentifikovan." });
            }

            try
            {
                await CreateAndSendPasswordCodeAsync(user, HttpContext.RequestAborted);
                return Ok(new { Message = "Kod za promjenu lozinke poslan je na vaš email." });
            }
            catch (Exception exception) when (
                exception is EmailDeliveryException or InvalidOperationException)
            {
                _logger.LogError(
                    exception,
                    "Password change code could not be sent for user {UserId}.",
                    user.Id);
                return StatusCode(
                    StatusCodes.Status503ServiceUnavailable,
                    new { Message = "Email trenutno nije moguće poslati. Pokušajte ponovo kasnije." });
            }
        }

        [HttpPost("change-password/confirm")]
        [Authorize]
        [EnableRateLimiting("PasswordReset")]
        public async Task<IActionResult> ConfirmPasswordChange(
            [FromBody] ConfirmEmailPasswordChangeRequestDto model)
        {
            var userId = User.FindFirstValue(ClaimTypes.NameIdentifier);
            var user = userId == null ? null : await _userManager.FindByIdAsync(userId);
            if (user == null)
            {
                return Unauthorized(new { Message = "Korisnik nije autentifikovan." });
            }

            if (!await IsPasswordCodeValidAsync(user, model.Code))
            {
                return BadRequest(new { Message = "Kod nije važeći ili je istekao." });
            }

            var resetToken = await _userManager.GeneratePasswordResetTokenAsync(user);
            var result = await _userManager.ResetPasswordAsync(user, resetToken, model.NewPassword);
            if (!result.Succeeded)
            {
                return BadRequest(new { Errors = result.Errors.Select(error => error.Description) });
            }

            await _userManager.RemoveAuthenticationTokenAsync(
                user,
                PasswordResetTokenProvider,
                PasswordResetTokenName);
            return Ok(new { Message = "Lozinka je uspješno promijenjena." });
        }

        [HttpPost("forgot-password")]
        [AllowAnonymous]
        [EnableRateLimiting("PasswordReset")]
        public async Task<IActionResult> ForgotPassword([FromBody] ForgotPasswordRequestDto model)
        {
            var user = await _userManager.FindByEmailAsync(model.Email);
            if (user?.Email is not null)
            {
                try
                {
                    await CreateAndSendPasswordCodeAsync(user, HttpContext.RequestAborted);
                }
                catch (Exception exception) when (
                    exception is EmailDeliveryException or InvalidOperationException)
                {
                    _logger.LogError(
                        exception,
                        "Password reset email could not be sent for user {UserId}.",
                        user.Id);
                }
            }

            return Ok(new
            {
                Message = "Ako račun postoji, poslan je kod za resetovanje lozinke."
            });
        }

        [HttpPost("reset-password")]
        [AllowAnonymous]
        [EnableRateLimiting("PasswordReset")]
        public async Task<IActionResult> ResetPassword([FromBody] ResetPasswordRequestDto model)
        {
            var user = await _userManager.FindByEmailAsync(model.Email);
            if (user == null || !await IsPasswordCodeValidAsync(user, model.Code))
            {
                return BadRequest(new { Message = "Kod nije važeći ili je istekao." });
            }

            var resetToken = await _userManager.GeneratePasswordResetTokenAsync(user);
            var result = await _userManager.ResetPasswordAsync(user, resetToken, model.NewPassword);
            if (!result.Succeeded)
            {
                return BadRequest(new { Errors = result.Errors.Select(error => error.Description) });
            }

            await _userManager.RemoveAuthenticationTokenAsync(
                user,
                PasswordResetTokenProvider,
                PasswordResetTokenName);
            return Ok(new { Message = "Lozinka je uspješno promijenjena." });
        }

        [HttpPost("set-password-dev")]
        [AllowAnonymous]
        public async Task<IActionResult> SetPasswordDev([FromBody] SetPasswordRequestDto model)
        {
            if (!_environment.IsDevelopment())
            {
                return NotFound();
            }

            if (!ModelState.IsValid)
            {
                return BadRequest(ModelState);
            }

            var user = await _userManager.FindByIdAsync(model.UserId);
            if (user == null)
            {
                return NotFound(new { Message = "Korisnik nije pronađen" });
            }

            IdentityResult result;

            if (string.IsNullOrWhiteSpace(user.PasswordHash))
            {
                result = await _userManager.AddPasswordAsync(user, model.NewPassword);
            }
            else
            {
                var token = await _userManager.GeneratePasswordResetTokenAsync(user);
                result = await _userManager.ResetPasswordAsync(user, token, model.NewPassword);
            }

            if (!result.Succeeded)
            {
                return BadRequest(new { Errors = result.Errors.Select(e => e.Description) });
            }

            return Ok(new { Message = "Lozinka je uspješno postavljena" });
        }

        private async Task<string> GenerateJwtToken(User user)
        {
            var jwtSettings = _configuration.GetSection("JwtSettings");
            var secretKey = jwtSettings["SecretKey"];
            var roles = await _userManager.GetRolesAsync(user);
            if (string.IsNullOrEmpty(user.SecurityStamp))
                throw new InvalidOperationException("Cannot issue a token without a security stamp.");

            if (roles.Count == 0)
            {
                // Defensive fallback so token still carries a usable role claim.
                var fallbackRole = ResolveRoleForUser(user);
                roles = new List<string> { fallbackRole };
            }

            var claims = new List<Claim>
            {
                new Claim(ClaimTypes.NameIdentifier, user.Id),
                new Claim(ClaimTypes.Email, user.Email!),
                new Claim(ClaimTypes.Name, $"{user.FirstName} {user.LastName}"),
                new Claim(JwtRegisteredClaimNames.Jti, Guid.NewGuid().ToString()),
                new Claim(TokenRevocationService.CredentialVersionClaim,
                    TokenRevocationService.CredentialVersion(user.SecurityStamp))
            };

            foreach (var role in roles)
            {
                claims.Add(new Claim(ClaimTypes.Role, role));
            }

            var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(secretKey!));
            var credentials = new SigningCredentials(key, SecurityAlgorithms.HmacSha256);
            var expires = DateTime.UtcNow.AddMinutes(Convert.ToDouble(jwtSettings["ExpirationMinutes"]));

            var token = new JwtSecurityToken(
                issuer: jwtSettings["Issuer"],
                audience: jwtSettings["Audience"],
                claims: claims,
                expires: expires,
                signingCredentials: credentials
            );

            return new JwtSecurityTokenHandler().WriteToken(token);
        }

        private async Task CreateAndSendPasswordCodeAsync(
            User user,
            CancellationToken cancellationToken)
        {
            var code = RandomNumberGenerator.GetInt32(0, 100_000_000).ToString("D8");
            var expiresAt = DateTimeOffset.UtcNow.AddMinutes(10);
            var tokenValue = string.Join(
                '|',
                expiresAt.ToString("O", CultureInfo.InvariantCulture),
                HashPasswordCode(user.Id, code));

            var saveResult = await _userManager.SetAuthenticationTokenAsync(
                user,
                PasswordResetTokenProvider,
                PasswordResetTokenName,
                tokenValue);
            if (!saveResult.Succeeded)
            {
                throw new InvalidOperationException(
                    "Could not store the password reset code.");
            }

            try
            {
                await _emailSender.SendEmailAsync(
                    user.Email!,
                    "Kod za lozinku - HealthTrack",
                    $"Vaš kod je {code}. Ističe za 10 minuta. Ako niste tražili promjenu lozinke, zanemarite ovu poruku.",
                    $"<p>Vaš kod za promjenu lozinke je:</p><p><strong>{code}</strong></p>" +
                    "<p>Kod ističe za 10 minuta. Ako niste tražili promjenu lozinke, zanemarite ovu poruku.</p>",
                    cancellationToken);
            }
            catch
            {
                await _userManager.RemoveAuthenticationTokenAsync(
                    user,
                    PasswordResetTokenProvider,
                    PasswordResetTokenName);
                throw;
            }
        }

        private async Task<bool> IsPasswordCodeValidAsync(User user, string code)
        {
            var storedToken = await _userManager.GetAuthenticationTokenAsync(
                user,
                PasswordResetTokenProvider,
                PasswordResetTokenName);
            if (storedToken is null)
            {
                return false;
            }

            var separator = storedToken.IndexOf('|');
            if (separator <= 0 ||
                !DateTimeOffset.TryParse(
                    storedToken[..separator],
                    CultureInfo.InvariantCulture,
                    DateTimeStyles.RoundtripKind,
                    out var expiresAt) ||
                expiresAt <= DateTimeOffset.UtcNow)
            {
                return false;
            }

            byte[] expectedHash;
            try
            {
                expectedHash = Convert.FromBase64String(storedToken[(separator + 1)..]);
            }
            catch (FormatException)
            {
                return false;
            }

            var actualHash = Convert.FromBase64String(HashPasswordCode(user.Id, code));
            return expectedHash.Length == actualHash.Length &&
                   CryptographicOperations.FixedTimeEquals(expectedHash, actualHash);
        }

        private string HashPasswordCode(string userId, string code)
        {
            var secretKey = _configuration["JwtSettings:SecretKey"];
            if (string.IsNullOrWhiteSpace(secretKey))
            {
                throw new InvalidOperationException("JWT signing key is not configured.");
            }

            using var hmac = new HMACSHA256(Encoding.UTF8.GetBytes(secretKey));
            var value = Encoding.UTF8.GetBytes($"{userId}:{code}");
            return Convert.ToBase64String(hmac.ComputeHash(value));
        }

        private async Task EnsureUserRoleAssignment(User user)
        {
            var roles = await _userManager.GetRolesAsync(user);
            if (roles.Count > 0)
            {
                return;
            }

            var fallbackRole = ResolveRoleForUser(user);
            if (!await _roleManager.RoleExistsAsync(fallbackRole))
            {
                await _roleManager.CreateAsync(new IdentityRole(fallbackRole));
            }

            await _userManager.AddToRoleAsync(user, fallbackRole);
        }

        private static string ResolveRoleForUser(User user)
        {
            if (user is Patient)
            {
                return "Patient";
            }

            if (user is Doctor)
            {
                return "Doctor";
            }

            return "User";
        }
        private async Task<string?> ResolveDoctorSpecialization(User user)
        {
            if (user is Doctor doctor)
            {
                return doctor.Specialization;
            }

            return await _userManager.Users
                .OfType<Doctor>()
                .Where(d => d.Id == user.Id)
                .Select(d => d.Specialization)
                .FirstOrDefaultAsync();
        }
}
        }
