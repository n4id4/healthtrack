# Appointment email worker

The appointment reminder endpoint saves the in-app notification and, when
requested and an email address exists, an email outbox record in the same
database save. With `AppointmentEmailQueue__Enabled=true`, the API publishes
pending records to RabbitMQ with publisher confirms. The separate email worker
consumes them and uses the existing SMTP or Mailtrap sender. Messages and
queues are durable; failures are logged and retried. A sent record prevents
ordinary duplicate deliveries. SMTP does not support exactly-once delivery:
if the worker stops after the provider accepts a message but before the
database commit, the email can be sent again.

The API responds that the email is waiting to be sent, not that it was
delivered. Other existing email flows are unchanged. The local API defaults to
the previous synchronous behavior unless the queue is explicitly enabled.

## Docker Compose (development/demo)

Install Docker Desktop and start it. Copy `.env.example` to `.env` and replace
the placeholders with your own credentials and a random JWT secret of at
least 32 characters. SQL Server requires a strong password; avoid semicolons
in it because it is embedded in the connection string. Configure either SMTP
or Mailtrap as described in `HealthTrackApp/EMAIL-SETUP.md`. Do not commit
`.env` or use the example credentials as real secrets.

```powershell
Copy-Item .env.example .env
# Edit .env before starting
docker compose up --build -d
docker compose logs -f api email-worker
```

The API is exposed at port 5183. SQL Server and RabbitMQ are private to the
Compose network. Named volumes retain the database and RabbitMQ state across
container restarts. On first startup the API applies migrations and seeds demo
data because this Compose setup uses the Development environment. It is not a
production configuration; demo accounts and development endpoints are enabled.
The development seeder also adds fictional measurements, journal entries,
appointments, diagnoses, therapy and notifications to the demo accounts. A
database seed marker prevents this additional set from being inserted again on
restart; it does not refresh older dates. Existing real-user records are not
replaced.

The `.env` file is the source of the Compose settings, including the API port,
SQL database/host, JWT settings, RabbitMQ connection, email provider, and
heart-risk model settings. Compose passes these as .NET environment variables;
it does not copy `.env` into containers. Use `SQL_DATABASE=210029` for the
project database. Changing this setting alone targets a different database;
it does not rename an existing one or transfer its data. Changing SQL or RabbitMQ passwords in `.env` alone does
not rotate credentials already stored in existing volumes. Do not remove
volumes to apply configuration changes.

After changing `.env` or source code, apply changes with `docker compose up
--build -d`. Flutter requires `--dart-define=API_BASE_URL=...` when running
and building; see `health_track_ui/README.md` for platform-specific commands.
The API URL is not secret and is compiled into the Flutter build.

For running the API outside Docker, .NET does not automatically load the
Compose `.env` file. Provide equivalent `ConnectionStrings__DefaultConnection`,
`JwtSettings__SecretKey`, `JwtSettings__Issuer`, `JwtSettings__Audience`,
`JwtSettings__ExpirationMinutes`, `HeartRisk__ModelPath`,
`HeartRisk__ModerateThreshold`, `HeartRisk__HighThreshold`,
`HeartRisk__DuplicateWindowDays`, and `Email__Provider` environment variables
or .NET user secrets, plus provider settings from `HealthTrackApp/EMAIL-SETUP.md`.
Set `ASPNETCORE_URLS=http://0.0.0.0:5183` and start with
`dotnet run --project HealthTrackApp/API.csproj --no-launch-profile`. A local
SQL connection and model path are needed rather than Docker-only hostnames.
The queue remains disabled locally unless `AppointmentEmailQueue__Enabled`
is set to true and RabbitMQ settings are supplied.

To stop without deleting data, run `docker compose down`. Changing the
RabbitMQ or SQL credentials in `.env` does not update existing named volumes;
rotate credentials inside the respective service instead. If email delivery
fails, inspect worker logs and correct the provider configuration; failed
messages remain queued and are retried.

On a delivery error, the worker waits 30 seconds and republishes the message
to the back of the queue before acknowledging the original. This prevents a
single failing message from permanently blocking other queued emails, though
each failed attempt delays this single worker for 30 seconds.

## Reviewer patient accounts

The Development API automatically creates and populates the five reviewer
accounts at startup, both with Compose and when running the API directly.
No extra file, flag or provisioning command is needed. Their email addresses
are listed in `HealthTrackApp/ReviewerStartupSeeder.cs`. On a fresh database,
their password is the same public demo password as the other demo accounts:
`HealthTrackDemo2026!`.

All records are fictional. Existing demo accounts keep their passwords and
profile changes; the public demo password applies only to newly created
accounts. A per-account marker prevents duplicate records or restoration of
deleted records. An existing non-demo account with one of these addresses is
not modified; the API stops with an error so the conflict can be resolved.
No email is sent. This runs only in Development: never expose a Development
instance or use its public demo credentials for real data.

The optional provisioner can also create other accounts manually by providing
JSON on standard input:

```powershell
Get-Content -Raw 'C:\private\reviewer-accounts.json' | docker compose run --build --rm -T reviewer-provisioner
```

The tool creates Patient accounts with fictitious profile data and does not
send email. New accounts have a fictional date of birth and gender compatible
with the heart-risk model's input requirements. Existing accounts are skipped without changing their role or
password; their owners must use their existing credentials. If any creation
fails, new accounts from that run are rolled back. Keep the private file out
of source control and delete it securely when it is no longer needed. Anyone running their own Docker instance needs their own private input; the
credentials and accounts are not distributed with the project.

To explicitly add fictional health records to an existing **demo patient**
account, after the development API has initialized the database, run:

```powershell
docker compose run --build --rm -T reviewer-provisioner --seed-patient reviewer@edu.fit.ba
```

Only use an account whose owner has agreed to fictional data: doctors can see
the records. This adds measurements, appointments, a diagnosis, therapy,
journal entries and an in-app notification if enabled. No email is sent and
the profile and password are unchanged. A per-account marker prevents repeat
insertion; it does not restore deleted demo records. To test heart-risk
assessment, the profile must also have a supported gender and age 32–70; the
account holder can change these in profile settings if necessary. The
assessment requires the latest systolic and diastolic measurements to have
the same timestamp and also needs weight and height.
