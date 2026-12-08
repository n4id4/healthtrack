# Email setup

The API sends welcome messages and password reset codes through SMTP. Configure
these settings outside source control; never put SMTP credentials in
`appsettings.json` or commit them.

Required settings:

| Setting | Example |
| --- | --- |
| `Email:Smtp:Host` | `smtp.gmail.com` |
| `Email:Smtp:Port` | `587` |
| `Email:Smtp:Username` | Mailbox login |
| `Email:Smtp:Password` | Provider app password or SMTP credential |
| `Email:Smtp:Security` | `StartTls` (port 587) or `SslOnConnect` (port 465) |
| `Email:FromAddress` | Verified sender address |
| `Email:FromName` | `HealthTrack` |

For local development, store these values with .NET User Secrets:

```powershell
dotnet user-secrets init --project HealthTrackApp/API.csproj
dotnet user-secrets set "Email:Smtp:Host" "smtp.gmail.com" --project HealthTrackApp/API.csproj
dotnet user-secrets set "Email:Smtp:Port" "587" --project HealthTrackApp/API.csproj
dotnet user-secrets set "Email:Smtp:Username" "your-mailbox@example.com" --project HealthTrackApp/API.csproj
dotnet user-secrets set "Email:Smtp:Password" "your-provider-app-password" --project HealthTrackApp/API.csproj
dotnet user-secrets set "Email:Smtp:Security" "StartTls" --project HealthTrackApp/API.csproj
dotnet user-secrets set "Email:FromAddress" "your-mailbox@example.com" --project HealthTrackApp/API.csproj
dotnet user-secrets set "Email:FromName" "HealthTrack" --project HealthTrackApp/API.csproj
```

In deployment, provide the equivalent environment variables, replacing `:`
with `__` (for example `Email__Smtp__Host`). Use the SMTP/app password issued
by the provider, not an account's regular sign-in password.

Password codes are single-use, expire after 10 minutes, are stored as keyed
hashes in the existing ASP.NET Identity token table, and the password email
endpoints are rate-limited. The forgot-password response intentionally does
not disclose whether an email address is registered.

## Mailtrap Email API (alternativa SMTP-u)

```powershell
dotnet user-secrets set "Email:Provider" "Mailtrap"
dotnet user-secrets set "Email:Mailtrap:ApiToken" "<API_TOKEN>"
dotnet user-secrets set "Email:FromAddress" "hello@demomailtrap.co"
dotnet user-secrets set "Email:FromName" "HealthTrack"
```

Env varijable: `Email__Provider`, `Email__Mailtrap__ApiToken`, `Email__FromAddress`.
Postavi i `Email__Mailtrap__Endpoint` na `https://send.api.mailtrap.io/api/send`
(u Dockeru se postavlja kao `MAILTRAP_ENDPOINT` u `.env`).
Logove slanja provjeri na https://mailtrap.io/sending/email_logs
