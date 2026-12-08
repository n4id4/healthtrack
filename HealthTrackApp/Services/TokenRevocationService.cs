using System.Globalization;
using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using Domain.Entities;
using Infrastructure.Data;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace API.Services;

public sealed class TokenRevocationService(ApplicationDbContext db, ILogger<TokenRevocationService> logger)
{
    private const string Provider = "HealthTrackRevokedJwt";
    public const string CredentialVersionClaim = "credential_version";

    public static string CredentialVersion(string securityStamp) =>
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(securityStamp)));

    public async Task ValidateAsync(TokenValidatedContext context)
    {
        var userId = context.Principal?.FindFirstValue(ClaimTypes.NameIdentifier);
        var tokenId = context.Principal?.FindFirstValue(JwtRegisteredClaimNames.Jti);
        var credentialVersion = context.Principal?.FindFirstValue(CredentialVersionClaim);
        if (string.IsNullOrEmpty(userId) || !Guid.TryParse(tokenId, out _) ||
            string.IsNullOrEmpty(credentialVersion))
        {
            context.Fail("Token is missing its identity or identifier.");
            return;
        }

        var stamp = await db.Set<User>().AsNoTracking()
            .Where(user => user.Id == userId)
            .Select(user => user.SecurityStamp)
            .SingleOrDefaultAsync(context.HttpContext.RequestAborted);
        if (string.IsNullOrEmpty(stamp) || credentialVersion != CredentialVersion(stamp))
        {
            context.Fail("Token credentials have changed.");
            return;
        }

        if (await db.Set<IdentityUserToken<string>>().AsNoTracking().AnyAsync(
            token => token.UserId == userId && token.LoginProvider == Provider && token.Name == tokenId,
            context.HttpContext.RequestAborted))
            context.Fail("Token has been revoked.");
    }

    public async Task<bool> RevokeAsync(ClaimsPrincipal principal, CancellationToken cancellationToken)
    {
        var userId = principal.FindFirstValue(ClaimTypes.NameIdentifier);
        var tokenId = principal.FindFirstValue(JwtRegisteredClaimNames.Jti);
        var expiration = principal.FindFirstValue(JwtRegisteredClaimNames.Exp);
        if (string.IsNullOrEmpty(userId) || !Guid.TryParse(tokenId, out _) ||
            !long.TryParse(expiration, NumberStyles.None, CultureInfo.InvariantCulture, out var expiresAt))
        {
            logger.LogWarning("Cannot revoke a token without valid identity, identifier and expiration.");
            return false;
        }

        var tokens = db.Set<IdentityUserToken<string>>();
        var existing = await tokens.Where(token => token.UserId == userId && token.LoginProvider == Provider)
            .ToListAsync(cancellationToken);
        foreach (var token in existing)
        {
            if (long.TryParse(token.Value, NumberStyles.None, CultureInfo.InvariantCulture, out var expiry) &&
                expiry <= DateTimeOffset.UtcNow.ToUnixTimeSeconds())
                tokens.Remove(token);
        }

        if (!existing.Any(token => token.Name == tokenId))
        {
            tokens.Add(new IdentityUserToken<string>
            {
                UserId = userId,
                LoginProvider = Provider,
                Name = tokenId,
                Value = expiresAt.ToString(CultureInfo.InvariantCulture)
            });
        }
        await db.SaveChangesAsync(cancellationToken);
        return true;
    }
}
