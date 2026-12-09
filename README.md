# HealthTrack

## Pokretanje

Potrebni su Docker Desktop i `.env` konfiguracija. Preuzmi projekat s
[GitHub repozitorija](https://github.com/n4id4/healthtrack), a buildove s
[GitHub Releases](https://github.com/n4id4/healthtrack/releases). Raspakuj
`env-tajne.zip` u folder projekta tako da se `.env` nalazi pored
`docker-compose.yml`. Lozinku za arhivu preuzmi putem DL sistema.

U PowerShellu, iz foldera projekta pokreni:

```powershell
docker compose up --build -d
```

Sačekaj da se servisi pokrenu. API dokumentacija je na
[http://localhost:5183/swagger](http://localhost:5183/swagger).

- Android: instaliraj `app-release.apk` na emulator i pokreni aplikaciju.
- Windows: pokreni EXE iz Windows Release foldera; ostale datoteke ostavi uz njega.

Za gašenje servisa:

```powershell
docker compose down
```

Ova naredba čuva podatke.

## Demo profili

Na novoj Development bazi svi računi ispod koriste lozinku
**`HealthTrackDemo2026!`**.

| Uloga | E-mail | Aplikacija |
|---|---|---|
| Administrator | `admin@healthtrack.local` | Windows |
| Doktor | `doctor@healthtrack.local` | Windows |
| Doktor | `doctor2@healthtrack.local` | Windows |
| Pacijent | `patient@healthtrack.local` | Android |
| Pacijent | `patient2@healthtrack.local` | Android |
| Pacijent | `patient3@healthtrack.local` | Android |
| Pacijent - demo pregled | `elmir.babovic@edu.fit.ba` | Android |
| Pacijent - demo pregled | `denis@edu.fit.ba` | Android |
| Pacijent - demo pregled | `amel.music@edu.fit.ba` | Android |
| Pacijent - demo pregled | `adil.eminagic@edu.fit.ba` | Android |
| Pacijent - demo pregled | `adil@edu.fit.ba` | Android |

HealthTrackDemo2026! --> password za sve account-e

Ovo su demo računi za lokalni Development sistem, ne za produkciju. Već
postojeći računi zadržavaju svoje lozinke.
