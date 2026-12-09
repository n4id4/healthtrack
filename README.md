# HealthTrack

HealthTrack je aplikacija za praćenje zdravstvenih podataka, termina i terapija.
Backend koristi ASP.NET Core, SQL Server i RabbitMQ, a korisnička aplikacija
Flutter. Upute ispod opisuju lokalno pokretanje u Development okruženju.

## Potrebni alati

- Docker Desktop s uključenim Docker Composeom i program za otvaranje
  zaštićenih ZIP arhiva.
- Za pokretanje APK-a: Android emulator ili odgovarajući Android uređaj.
- Za pokretanje Windows aplikacije: Windows računar.
- Za pokretanje iz izvornog koda dodatno su potrebni Git, Flutter SDK s
  Dartom 3.10.7 ili novijim, Android Studio s Android SDK-om te za Windows
  build Visual Studio 2022 s C++ Desktop Development workloadom.

Mobilna aplikacija koristi se za pacijenta, a desktop za doktora i
administratora. Potrebna je internetska veza za preuzimanje Docker imagea i
paketa pri prvom pokretanju.

## 1. Preuzimanje za pregled rada

Na GitHubu otvoriti predanu verziju u sekciji **Releases** i preuzeti ZIP
arhivu s buildovima. Raspakovati je i sačuvati cijeli Windows Release folder.
Za backend preuzeti izvorni kod iste verzije s GitHuba.

U korijenu izvornog koda nalazi se zasebna zaštićena arhiva `.env-tajne.zip`.
Raspakovati je u isti folder tako da se `.env` nalazi pored
`docker-compose.yml`. Šifra za arhivu dostavlja se putem DL sistema. Ako
`.env` već postoji, ne prepisivati ga bez provjere, posebno ako su na tom
računaru već pokretani Docker servisi s postojećim podacima.

Ako se projekt preuzima pomoću Gita:

U terminalu:

```powershell
git clone https://github.com/n4id4/healthtrack.git
cd healthtrack
```

Ako je repozitorij privatan, potreban je pristup repozitoriju.

## 2. Pokretanje backenda

Pokrenuti Docker Desktop i sačekati da Docker bude spreman. Zatim u PowerShellu
iz korijena izvornog koda, gdje se nalazi `docker-compose.yml`, pokrenuti:

```powershell
docker compose up --build -d
docker compose ps
```

Prvi put izgradnja i inicijalizacija mogu potrajati. Kada je API spreman,
Swagger je dostupan na [http://localhost:5183/swagger](http://localhost:5183/swagger).
Ako se još ne otvara, provjeriti logove:

```powershell
docker compose logs -f api
```

Development API automatski primjenjuje migracije te kreira demo račune i
izmišljene podatke. Naziv baze je `210029`. Podaci se čuvaju u Docker
volumenu i ostaju nakon običnog gašenja servisa.

Demo konfiguracija ne sadrži Mailtrap token. Za stvarno slanje e-mailova
potrebno je token dostaviti privatno te unijeti ga u `MAILTRAP_API_TOKEN` u
raspakovanoj `.env` datoteci; `EMAIL_FROM_ADDRESS` mora odgovarati odobrenom
pošiljaocu za taj token. Nakon izmjene pokrenuti `docker compose up -d`.
Bez toga e-mail funkcije, uključujući kodove za resetovanje lozinke, ne rade.
Detalji su u [uputama za e-mail](HealthTrackApp/EMAIL-SETUP.md). Lokalna demo
konfiguracija nije za produkciju.

## 3. Pokretanje aplikacija

Za pregled instalirati `app-release.apk` na Android emulator i pokrenuti ga.
Na Windowsu otvoriti EXE iz raspakovanog desktop Release foldera; ostale
datoteke iz tog foldera moraju ostati uz EXE.

Adresa API-ja se ugrađuje u aplikacije pri izradi builda. Build s adresom
`http://10.0.2.2:5183` namijenjen je Android emulatoru, a Windows build s
`http://localhost:5183` računaru na kojem radi backend. Za fizički Android
uređaj potreban je build s mrežnom IP adresom backend računara dostupnom
uređaju.

### Alternativa: pokretanje iz izvornog koda

U novom terminalu, iz korijena projekta:

```powershell
cd health_track_ui
flutter pub get
flutter devices
```

Pokrenuti Android emulator i, nakon što se pojavi u `flutter devices`, pokrenuti
mobilnu aplikaciju:

```powershell
flutter run -d android --dart-define=API_BASE_URL=http://10.0.2.2:5183
```

Za Windows desktop:

```powershell
flutter run -d windows --dart-define=API_BASE_URL=http://localhost:5183
```

`10.0.2.2` je adresa računara iz Android emulatora. Na fizičkom uređaju
umjesto nje treba koristiti mrežnu IP adresu računara dostupnu uređaju.
Ako je u `.env` promijenjen `API_PORT`, prilagoditi i port u naredbama.
Više detalja nalazi se u [uputama za Flutter](health_track_ui/README.md).

## 4. Demo računi

Na novoj Development bazi automatski nastaju računi za pregled rada s
odgovarajućim e-mail adresama. Lozinka za novokreirane pregledne i druge demo
račune je **`HealthTrackDemo2026!`**.

| Uloga | Demo e-mail | Platforma |
|---|---|---|
| Administrator | `admin@healthtrack.local` | Windows desktop |
| Doktor | `doctor@healthtrack.local` | Windows desktop |
| Pacijent | `patient@healthtrack.local` | Android |

Pregledavači se mogu prijaviti i svojim predviđenim e-mail adresama na
mobilnoj aplikaciji. Njihovi profili već sadrže izmišljene podatke. Pri
ponovnom pokretanju postojeći računi i njihove lozinke se ne mijenjaju;
navedena demo lozinka važi za novokreirane račune.

## Zaustavljanje

U korijenu projekta:

```powershell
docker compose down
```

Ova naredba ne briše Docker volumene s podacima. Pri sljedećem pokretanju
koristiti `docker compose up -d`.

## Priprema buildova za predaju

Iz foldera `health_track_ui` na Windows računaru pokrenuti:

```powershell
flutter pub get
flutter build apk --release --dart-define=API_BASE_URL=http://10.0.2.2:5183
flutter build windows --release --dart-define=API_BASE_URL=http://localhost:5183
```

U jednu arhivu, npr. `fit-build-20gg-mm-dd.zip`, uključiti:

- `health_track_ui/build/app/outputs/flutter-apk/app-release.apk`;
- cijeli sadržaj `health_track_ui/build/windows/x64/runner/Release`, uključujući
  EXE i sve prateće datoteke.

U build ZIP i GitHub Release ne uključivati `.env` niti druge osjetljive
konfiguracijske datoteke. Zasebnu zaštićenu `.env-tajne.zip` arhivu postaviti
u korijen projekta. Za finalnu predaju napraviti immutable release najprije
kao draft, dodati build ZIP, provjeriti sadržaj i zatim objaviti. Na DL se
predaju link na tačan release i šifra za `.env` arhivu. Nakon roka ne mijenjati
repozitorij ni release.

## Dodatna dokumentacija

- [Flutter aplikacija i demonstracija](health_track_ui/README.md)
- [Docker Compose, RabbitMQ i e-mail](MICROSERVICES.md)
- [Sistem preporuka za zdravlje srca](recommender-dokumentacija.md)
