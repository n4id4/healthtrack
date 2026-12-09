# Sistem preporuka za zdravlje srca

## Namjena

HealthTrack sadrži sistem koji na zahtjev pacijenta procjenjuje vjerovatnoću
pojave koronarne bolesti srca u narednih deset godina. Na osnovu procjene
generiše preporuku kada je rizik umjeren ili visok.

Ovo je **istraživački prototip, a ne medicinski uređaj ili dijagnoza**.
Rezultat ne zamjenjuje pregled, dijagnostiku ili savjet ljekara i ne treba ga
koristiti kao jedini osnov za odluke o zdravlju.

Sistem nije zasnovan na pronalaženju sličnih korisnika ili preporučivanju
lijekova. Kombinuje model mašinskog učenja za procjenu rizika s unaprijed
definisanim pravilima za izbor poruke.

## Ulazni podaci

Sistem koristi podatke prijavljenog pacijenta:

- datum rođenja, iz kojeg se računa dob;
- spol iz korisničkog profila, mapiran na numerički ulaz modela;
- posljednji sistolički i dijastolički krvni pritisak;
- posljednju tjelesnu težinu u kilogramima i visinu u centimetrima.

Iz težine i visine izračunava se indeks tjelesne mase: `BMI = kg / m²`.
Model dobija pet karakteristika: spol, dob, sistolički pritisak, dijastolički
pritisak i BMI. Datum i vrijeme posljednjih mjerenja prikazuju se uz rezultat;
stariji podaci mogu dati manje pouzdanu procjenu.

Za procjenu pacijent mora potvrditi da mu nije dijagnosticirana koronarna
bolest srca. Potrebna je dob od 32 do 70 godina, uključivo, te spol koji se
može mapirati na ulaz modela (`M`, `Muško`, `Muški`, `F`, `Žensko` ili
`Ženski`). Mjerenja moraju postojati, biti veća od nule i ne smiju imati datum
u budućnosti. Sistolički i dijastolički pritisak moraju biti iz istog mjerenja,
odnosno imati isto vrijeme unosa. Ako uslovi nisu ispunjeni, API vraća grešku
umjesto procjene.

## Model i obrada

Model koristi **ML.NET binarnu klasifikaciju**. Program za treniranje u
[`HealthTrack.ModelTrainer/Program.cs`](./HealthTrack.ModelTrainer/Program.cs)
spaja pet ulaznih karakteristika u vektor, primjenjuje normalizaciju
`NormalizeMeanVariance` i trenira logističku regresiju
`SdcaLogisticRegression`. Ciljna oznaka `TenYearChd` označava ishod 0 ili 1.
Model vraća procijenjenu vjerovatnoću između 0 i 1; aplikacija je prikazuje kao
procenat.

Program dijeli učitani trening skup na trening i validaciju u omjeru 80:20
koristeći seed 42. Zatim obrađuje poseban testni CSV bez treniranja na njemu.
Ispisuje broj zapisa, tačnost, osjetljivost, specifičnost, AUC i Brierov
rezultat; na validacijskom skupu dodatno ispituje pragove i kalibraciju.
Numeričke vrijednosti tih metrika nisu ovdje navedene jer nisu potvrđene za
trenutno isporučeni model. Sam ispis metrika ne predstavlja kliničku validaciju.

Program za treniranje koristi datoteke
[`framingham_trening.csv`](./HealthTrack.ModelTrainer/Data/framingham_trening.csv)
i [`framingham_test.csv`](./HealthTrack.ModelTrainer/Data/framingham_test.csv)
u projektu. CSV mora imati zaglavlje i kolone redom: `male`, `age`, `sysBP`,
`diaBP`, `BMI`, `TenYearCHD`. Podaci se učitavaju prema redoslijedu kolona.

Istrenirani artefakt
[`heart-risk-model.zip`](./HealthTrack.ModelTrainer/ModelArtifacts/heart-risk-model.zip)
učitava se pri radu API-ja; ponovno treniranje nije potrebno za običnu upotrebu.
Program za treniranje neće prepisati već postojeći model.

Za treniranje i evaluaciju pokrenuti `dotnet run --project
HealthTrack.ModelTrainer`. Program ispisuje rezultate i sprema model samo ako
`ModelArtifacts/heart-risk-model.zip` već ne postoji; postojeći model treba
sačuvati prije eventualne zamjene. API koristi postojeći artefakt i ne trenira
ga prilikom pokretanja.

## Pravila za preporuku

U podrazumijevanoj Compose konfiguraciji pragovi su:

| Procjena | Kategorija | Postupak |
|---|---|---|
| Manje od 10% | Nizak rizik | Prikazuje se procjena, bez kreiranja preporuke. |
| Od 10% do manje od 20% | Umjeren rizik | Kreira se preporuka da se rezultat razmotri s ljekarom pri narednoj posjeti. |
| 20% i više | Visok rizik | Kreira se preporuka da se razmotri skoriji pregled kod ljekara. |

Poruka za umjeren i visok rizik također navodi opće preventivne korake:
fizičku aktivnost, ograničavanje soli, izbjegavanje pušenja, održavanje zdrave
težine i redovno mjerenje pritiska. Pragovi su konfiguracijske vrijednosti
prototipa i nisu predstavljeni kao klinički validirane granice.

Preporuka se čuva u tabeli `Recommendations`. Ako su pacijentove obavijesti
u aplikaciji uključene, kreira se i obavijest tipa `Warning` za umjeren ili
`Alert` za visok rizik. Slanje e-maila zavisi od zasebne postavke za srčani
rizik i postojanja e-mail adrese; podrazumijevano je isključeno. E-mail se šalje
direktno, a greška pri slanju se bilježi i ne poništava već spremljenu
preporuku. Kreirana preporuka zato ne znači nužno da je e-mail isporučen ili
da je obavijest u aplikaciji uključena.

Radi smanjenja ponavljanja, sistem po podrazumijevanoj postavci ne kreira
novu preporuku ako za istog pacijenta u posljednjih 30 dana postoji preporuka
iste ili više kategorije. Prelazak iz umjerenog u visok rizik može kreirati
novu preporuku i unutar tog perioda.

## Korištenje u aplikaciji

1. Pokrenuti projekat prema [uputama za Docker](./MICROSERVICES.md) i
   [uputama za Flutter](./health_track_ui/README.md).
2. Prijaviti se kao pacijent, unijeti datum rođenja i podržanu vrijednost za
   spol te evidentirati krvni pritisak, težinu i visinu.
3. Na početnom ekranu pacijenta otvoriti **Procjena rizika od bolesti srca**.
4. Odgovoriti na pitanje o dijagnosticiranoj koronarnoj bolesti i odabrati
   **Izračunaj procjenu**.
5. Pregledati procenat, kategoriju i datume mjerenja. Preporuka se pri
   odgovarajućem riziku i uključenim obavijestima može vidjeti među
   obavijestima. E-mail je moguće zasebno uključiti na ekranu procjene.

Procjena se pokreće korisnikovim zahtjevom; ne opisuje se kao automatska
kontinuirana analiza svih pacijenata.

## API i konfiguracija

Autorizirani pacijent šalje `POST /api/heart-risk/assessment` s tijelom
`{"hasKnownCoronaryDisease": false}`. Identitet pacijenta uzima se iz tokena,
a ne iz zahtjeva. Odgovor uključuje `probability`, datume mjerenja, `notice`,
`band` i `recommendationCreated`. Posljednje polje označava da je preporuka
kreirana, ne da je poruka uspješno dostavljena.

Postavka e-maila dostupna je kroz `GET` i `PUT /api/heart-risk/email-preference`;
za `PUT` tijelo je npr. `{"enabled": true}`. API je dostupan samo ulozi
`Patient`.

Primjer konfiguracije nalazi se u [`.env.example`](./.env.example):

- `HEART_RISK_MODEL_PATH` — putanja do modela u API okruženju;
- `HEART_RISK_MODERATE_THRESHOLD=0.10`;
- `HEART_RISK_HIGH_THRESHOLD=0.20`;
- `HEART_RISK_DUPLICATE_WINDOW_DAYS=30`.

Za slanje e-maila potrebno je konfigurirati i pružaoca usluge prema
[uputama za pokretanje](./MICROSERVICES.md).

## Provjera

Tehnička provjera postojećeg modela, bez ponovnog treniranja:

```powershell
dotnet run --project HealthTrack.ModelTrainer -- --provjeri-model
```

Komanda učitava model i izvodi probnu procjenu na izmišljenim podacima.
Testovi pravila kategorija, preporuka, ponavljanja i slanja e-maila nalaze se u
[`RecommendationTests.cs`](./HealthTrack.Tests/RecommendationTests.cs). Za
stvarnu procjenu kvaliteta potrebni su dokumentovani skupovi podataka,
rezultati evaluacije odgovarajućeg modela i nezavisna stručna validacija.
