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
- Šifarnik lijekova: pregled, pretraga, dodavanje, uređivanje i brisanje
  lijekova koji nisu povezani s terapijom.
- API šifarnika vraća stranice od najviše 100 lijekova, a aplikacija učitava
  sve stranice kako bi pregled i izbor lijekova ostali potpuni.

### Doctor (Doktor)
- Pristup: Desktop i mobilna aplikacija
- Funkcionalnosti: Pregled termina, upravljanje pacijentima, dijagnoze, terapije
- Izvještaji uključuju statistiku vlastitih termina, uključujući otkazane:
  period ili pojedinačni datum, dan u sedmici, statusi i dani na grafikonima te
  tabela. Prikazuje se doktorov odjel; podaci drugih doktora nisu uključeni.
  Statistika se zasebno izvozi u PDF ili DOCX.
- Pri unosu terapije doktor može odabrati postojeći lijek ili unijeti novi.
  Podaci lijeka koji je povezan s terapijom ne mogu se mijenjati ili obrisati;
  nuspojave postojećeg lijeka ne mijenjaju se kroz obrazac terapije.

### Patient (Pacijent)
- Pristup: Samo mobilna aplikacija
- Funkcionalnosti: Pregled zdravstvenog kartona, termini, terapije, zdravstveni parametri
- Postavka obavijesti čuva se na računu: isključivanje zaustavlja kreiranje novih
  obavijesti u aplikaciji, ali zadržava postojeće. E-mail postavke su odvojene.
- Pacijent može pristupiti samo vlastitim zdravstvenim podacima. Doktori mogu
  pregledati i uređivati sve pacijente te dodavati dijagnoze i terapije.
- API lista pacijenata podržava filtere `NameGTE` i `LastNameGTE` te
  `Page` (počevši od 0) i `PageSize` (1–100). Ako se izostave, vraća se prva
  stranica do 100 rezultata; ako se navedu, oba parametra su potrebna.
  `totalCount` označava broj rezultata nakon filtriranja. Aplikacija dohvaća
  sve stranice i pretražuje učitane pacijente po imenu i prezimenu.

## Paginacija API-ja

Liste korisnika, pacijenata, doktora, lijekova, termina, terapija, dijagnoza,
dnevnika i obavijesti vraćaju `totalCount` i `resultList`. Parametar `page`
počinje od 0, a `pageSize` je najviše 100. Flutter za postojeće prikaze
automatski dohvaća sve stranice, bez vidljivih kontrola za paginaciju; time se
ograničava veličina pojedinačnog odgovora, ali ne i ukupna količina podataka
učitanih u aplikaciju. Brojač doktorovih obavijesti pregledava samo prvih 50.
Historija mjerenja i podaci za grafikone koriste zasebne postojeće odgovore.

## Preduvjeti

- Flutter SDK (3.10.7 ili noviji)
- Dart SDK
- Za Windows desktop: Visual Studio 2022 sa C++ Desktop Development workload
- Za Android: Android Studio sa Android SDK
- Backend API mora biti pokrenut (provjeri backend projekt u parent folderu)
- Za Docker Compose i asinhrone e-mail podsjetnike vidi [upute za mikroservise](../MICROSERVICES.md).
- Sistem preporuka za zdravlje srca opisan je u [dokumentaciji](../recommender-dokumentacija.md).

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

### Registracija pacijenta

1. Pokreni aplikaciju
2. Klikni na "Registrujte se"
3. Popuni formu:
   - Unesi lične podatke
   - Po želji dodaj pol, krvnu grupu i kontakt za hitne slučajeve
4. Klikni "Registruj se"

Javna registracija kreira samo pacijentske račune. Doktorske račune kreira
administrator kroz upravljanje korisnicima.

### Login

1. Unesi email i lozinku
2. Klikni "Prijavi se"
3. Automatski ćeš biti preusmjeren na odgovarajući dashboard prema ulozi

### Odjava

Odjava poništava token trenutne prijave na serveru, bez odjavljivanja drugih
uređaja. Potrebna je veza sa serverom; ako odjava ne uspije, aplikacija
prikazuje poruku i ostavlja korisnika prijavljenim radi ponovnog pokušaja.

Nakon promjene ili resetovanja lozinke sve postojeće prijave prestaju važiti.
Korisnik se treba ponovo prijaviti novom lozinkom. Prilikom prvog pokretanja
ove verzije API-ja potrebna je ponovna prijava zbog promjene formata tokena.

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
- Provjeri `API_BASE_URL` koji je proslijeđen pri pokretanju aplikacije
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

## Kratka demonstracija

1. Pokreni servise prema [uputama za Docker Compose](../MICROSERVICES.md) i
   aplikaciju pomoću naredbi iznad. Koristi demo račune i izmišljene podatke.
2. Kao administrator prikaži korisnike i šifarnik lijekova.
3. Kao doktor otvori pacijenta, njegove terapije i mjerenja, pregled termina
   te izvještaje. Za statistiku termina isprobaj filter i PDF/DOCX izvoz.
4. Kao pacijent na mobilnoj aplikaciji prikaži termine, terapije, parametre,
   dnevnik i obavijesti. Postavka obavijesti utiče samo na nove obavijesti u
   aplikaciji; e-mail je zaseban.
5. Za slanje e-maila potreban je ispravno konfigurisan pružalac usluge; sama
   obavijest o slanju u red čekanja ne potvrđuje da je e-mail isporučen.

Koristi probne podatke i izbjegavaj brisanje ili mijenjanje stvarnih zapisa.
Testovi se pokreću iz korijena projekta sa
`dotnet test HealthTrack.Tests/HealthTrack.Tests.csproj`, odnosno iz ovog
direktorija sa `flutter test`.

## Resursi

- [Flutter dokumentacija](https://docs.flutter.dev/)
- [Provider package](https://pub.dev/packages/provider)
- [HTTP package](https://pub.dev/packages/http)
