# HealthTrack UI - Flutter Aplikacija

Flutter aplikacija za HealthTrack sistem sa podrškom za desktop (Windows) i mobilne platforme (Android/iOS).

## Karakteristike

- **Multi-platforma**: Desktop (Windows), Android i iOS podrška
- **Role-based pristup**: Različiti ekrani za Admin, Doctor i Patient korisnike
- **Autentifikacija**: Integracija sa backend API-jem za login i registraciju
- **State Management**: Provider pattern za upravljanje stanjem
- **Persistent Storage**: SharedPreferences za čuvanje korisničkih podataka

## Tipovi korisnika i pristup

### Admin
- Pristup: Desktop i mobilna aplikacija
- Funkcionalnosti: Upravljanje korisnicima, doktorima, pacijentima i sistemskim postavkama

### Doctor (Doktor)
- Pristup: Desktop i mobilna aplikacija
- Funkcionalnosti: Pregled termina, upravljanje pacijentima, dijagnoze, terapije

### Patient (Pacijent)
- Pristup: Samo mobilna aplikacija
- Funkcionalnosti: Pregled zdravstvenog kartona, termini, terapije, zdravstveni parametri

## Preduvjeti

- Flutter SDK (3.10.7 ili noviji)
- Dart SDK
- Za Windows desktop: Visual Studio 2022 sa C++ Desktop Development workload
- Za Android: Android Studio sa Android SDK
- Backend API mora biti pokrenut (provjeri backend projekt u parent folderu)
- Za Docker Compose i asinhrone e-mail podsjetnike vidi [upute za mikroservise](../MICROSERVICES.md).

## Instalacija

1. Instalacija dependencija:
```bash
flutter pub get
```

2. API adresa se zadaje putem `--dart-define=API_BASE_URL=...`, bez izmjene
programskog koda. Adresa je obavezna i mora biti HTTP(S) origin bez `/api`.
Za stvarni uređaj koristite mrežnu IP adresu računara umjesto `localhost`.

## Pokretanje aplikacije

### Windows Desktop
```bash
flutter run -d windows --dart-define=API_BASE_URL=http://localhost:5183
```

### Android Emulator
```bash
flutter run -d android --dart-define=API_BASE_URL=http://10.0.2.2:5183
```

### iOS Simulator (samo na macOS)
```bash
flutter run -d ios --dart-define=API_BASE_URL=http://localhost:5183
```

API adresu treba zadati i pri izradi builda jer se ugrađuje u aplikaciju:

```bash
flutter build windows --release --dart-define=API_BASE_URL=http://localhost:5183
flutter build apk --release --dart-define=API_BASE_URL=http://10.0.2.2:5183
```

Port mora odgovarati vrijednosti `API_PORT` u backend `.env` datoteci. Za
stvarni uređaj koristite dostupnu mrežnu adresu API-ja. `--dart-define` nije
sigurno mjesto za lozinke, tokene ili druge tajne.

### Odabir uređaja
Prikaz svih dostupnih uređaja:
```bash
flutter devices
```

## Struktura projekta

```
lib/
├── models/              # Data modeli
│   ├── user_model.dart
│   ├── login_request.dart
│   └── register_request.dart
├── providers/           # State management (Provider)
│   └── auth_provider.dart
├── screens/             # UI ekrani
│   ├── auth/           # Login i Register ekrani
│   ├── admin/          # Admin dashboard
│   ├── doctor/         # Doctor portal
│   └── patient/        # Patient profil
├── services/            # API servisi
│   └── auth_service.dart
├── utils/              # Utility klase
│   └── api_constants.dart
└── main.dart           # Entry point i routing
```

## Testiranje autentifikacije

### Registracija novog korisnika

1. Pokreni aplikaciju
2. Klikni na "Registrujte se"
3. Popuni formu:
   - Izaberi tip korisnika (Patient, Doctor, Admin)
   - Unesi lične podatke
   - Za Patient: dodaj pol, krvnu grupu, hitni kontakt
   - Za Doctor: dodaj specijalizaciju i odjel
4. Klikni "Registruj se"

### Login

1. Unesi email i lozinku
2. Klikni "Prijavi se"
3. Automatski ćeš biti preusmjeren na odgovarajući dashboard prema ulozi

### Role-based routing

- **Admin korisnik** → Admin Panel (desktop i mobile)
- **Doctor korisnik** → Doktor Portal (desktop i mobile)
- **Patient korisnik** → Pacijent Profil (samo mobile)

## Backend konfiguracija

Prije testiranja, osiguraj da backend API radi:

1. Pokreni backend projekat (API projekat)
2. Provjeri da li API radi na `http://localhost:PORT`
3. Provjeri da li AuthController ima endpoint-e:
   - `POST /api/auth/login`
   - `POST /api/auth/register`

## Troubleshooting

### Greška "Greška pri povezivanju sa serverom"
- Provjeri da li je backend pokrenut
- Provjeri URL u `api_constants.dart`
- Za Android emulator koristi `10.0.2.2` umjesto `localhost`

### Token validation greška
- Token se automatski čuva u SharedPreferences
- Provjeri `expiresAt` datum u backend responsu

### Build greške
```bash
flutter clean
flutter pub get
flutter run
```

## Sljedeći koraci

Nakon testiranja login/register funkcionalnosti, možeš dodati:
- CRUD operacije za pacijente
- Appointment sistem
- Health journal funkcionalnosti
- Notifications
- Real-time ažuriranja

## Resursi

- [Flutter dokumentacija](https://docs.flutter.dev/)
- [Provider package](https://pub.dev/packages/provider)
- [HTTP package](https://pub.dev/packages/http)
