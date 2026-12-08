import 'app_localizations.dart';

class AppLocalizationsBs extends AppLocalizations {
  AppLocalizationsBs() : super('bs');

  @override
  String get appTitle => 'HealthTrack';

  @override
  String get login => 'Prijavi se';

  @override
  String get register => 'Registruj se';

  @override
  String get logout => 'Odjavi se';
  @override
  String get logoutFailed =>
      'Odjava nije uspjela. Provjerite vezu i pokušajte ponovo.';

  @override
  String get email => 'Email';

  @override
  String get password => 'Lozinka';

  @override
  String get confirmPassword => 'Potvrdi lozinku';

  @override
  String get firstName => 'Ime';

  @override
  String get lastName => 'Prezime';

  @override
  String get phoneNumber => 'Telefon';

  @override
  String get address => 'Adresa';

  @override
  String get dateOfBirth => 'Datum rođenja';

  @override
  String get selectDate => 'Izaberite datum';

  @override
  String get role => 'Uloga';

  @override
  String get userType => 'Tip korisnika';

  @override
  String get emailRequired => 'Email je obavezan';

  @override
  String get emailInvalid => 'Unesite validan email';

  @override
  String get passwordRequired => 'Lozinka je obavezna';

  @override
  String get passwordMinLength => 'Lozinka mora imati najmanje 6 karaktera';

  @override
  String get confirmPasswordRequired => 'Potvrda lozinke je obavezna';

  @override
  String get passwordsDoNotMatch => 'Lozinke se ne podudaraju';

  @override
  String get firstNameRequired => 'Ime je obavezno';

  @override
  String get lastNameRequired => 'Prezime je obavezno';

  @override
  String get selectDateOfBirth => 'Molimo izaberite datum rođenja';

  @override
  String get loginTitle => 'Prijavite se na vaš nalog';

  @override
  String get dontHaveAccount => 'Nemate nalog?';

  @override
  String get alreadyHaveAccount => 'Već imate nalog?';

  @override
  String get registrationTitle => 'Registracija';

  @override
  String get patientRegistrationInfo =>
      'Registracija je dostupna za pacijente. Doktorski račun kreira administrator.';

  @override
  String get registerSuccess => 'Uspješno ste se registrovali!';

  @override
  String get enterEmail => 'unesite@email.com';

  @override
  String get enterPassword => 'Unesite lozinku';

  @override
  String get forgotPassword => 'Zaboravili ste lozinku?';

  @override
  String get passwordResetTitle => 'Resetovanje lozinke';

  @override
  String get passwordResetCodeSent =>
      'Ako račun postoji, kod je poslan na email adresu.';

  @override
  String get passwordResetInputInvalid =>
      'Unesite važeći kod, lozinku od najmanje 6 znakova i ispravnu potvrdu.';

  @override
  String get passwordResetSuccess => 'Lozinka je uspješno promijenjena.';
  @override
  String get passwordChangedSignIn => 'Lozinka je uspješno promijenjena. Prijavite se novom lozinkom.';
  @override
  String get passwordChangeSessionError => 'Lozinka je promijenjena, ali lokalnu prijavu nije moguće ukloniti. Pokušajte se odjaviti.';

  @override
  String get emailVerificationCode => 'Kod iz emaila';

  @override
  String get newPassword => 'Nova lozinka';

  @override
  String get resetPassword => 'Promijeni lozinku';

  @override
  String get sendResetCode => 'Pošalji kod';

  @override
  String get resendCode => 'Pošalji kod ponovo';

  @override
  String get patient => 'Pacijent';

  @override
  String get doctor => 'Doktor';

  @override
  String get admin => 'Admin';

  @override
  String get gender => 'Pol';

  @override
  String get male => 'Muški';

  @override
  String get female => 'Ženski';

  @override
  String get other => 'Ostalo';

  @override
  String get bloodType => 'Krvna grupa';

  @override
  String get emergencyContact => 'Kontakt za hitne slučajeve';

  @override
  String get emergencyContactOptional => 'Kontakt za hitne slučajeve (opciono)';

  @override
  String get specialization => 'Specijalizacija';

  @override
  String get department => 'Odjel';

  @override
  String get phoneOptional => 'Telefon (opciono)';

  @override
  String get addressOptional => 'Adresa (opciono)';

  @override
  String get adminPanel => 'Admin Panel';

  @override
  String get doctorPortal => 'Doktor Portal';

  @override
  String get myProfile => 'Moj Profil';

  @override
  String get users => 'Korisnici';

  @override
  String get usersManagement => 'Upravljanje korisnicima';

  @override
  String get doctors => 'Doktori';

  @override
  String get doctorsManagement => 'Upravljanje doktorima';

  @override
  String get patients => 'Pacijenti';

  @override
  String get patientsManagement => 'Upravljanje pacijentima';

  @override
  String get settings => 'Postavke';

  @override
  String get systemSettings => 'Sistemske postavke';

  @override
  String get appointments => 'Termini';

  @override
  String get myAppointments => 'Moji zakazani termini';

  @override
  String get myPatients => 'Lista mojih pacijenata';

  @override
  String get diagnoses => 'Dijagnoze';

  @override
  String get diagnosesReview => 'Pregled dijagnoza';

  @override
  String get therapies => 'Terapije';

  @override
  String get therapiesManagement => 'Upravljanje terapijama';

  @override
  String get healthRecord => 'Zdravstveni karton';

  @override
  String get health => 'Zdravlje';

  @override
  String get quickAccess => 'Brzi pristup';

  @override
  String get recentActivity => 'Nedavne aktivnosti';

  @override
  String get noRecentActivity => 'Trenutno nemate aktivnosti';

  @override
  String get comingSoon => 'Uskoro dostupno';

  @override
  String get unknownRole => 'Nepoznata uloga korisnika';

  @override
  String get language => 'Jezik';

  @override
  String get bosnian => 'Bosanski';

  @override
  String get english => 'English';

  @override
  String get changeLanguage => 'Promijeni jezik';

  @override
  String get home => 'Početna';

  @override
  String get reports => 'Izvještaji';

  @override
  String get searchByNameAndSurname => 'Pretraga po imenu i prezimenu';

  @override
  String get search => 'Pretraži';

  @override
  String get retry => "Ponovo pokušaj";

  @override
  String get noPatients => "Bez pacijenata";

  @override
  String get nameAndSurname => 'Ime i prezime';

  @override
  String get status => 'Status';

  @override
  String get contact => 'Kontakt';

  @override
  String get addNewPatient => 'Dodaj novog pacijenta';

  @override
  String get details => 'Detalji';

  @override
  String get patientAddedSuccessfully => 'Pacijent uspješno dodan';

  @override
  String get newPatient => 'Novi pacijent';

  @override
  String get enterFullName => 'Unesite ime i prezime';

  @override
  String get enterPhoneNumber => 'Unesite broj telefona';

  @override
  String get phoneRequired => 'Broj telefona je obavezan';

  @override
  String get height => 'Visina';

  @override
  String get weight => 'Težina';

  @override
  String get medicalHistory => 'Medicinska historija';

  @override
  String get enterDiagnosis => 'Unesite dijagnozu';

  @override
  String get enterTherapy => 'Unesite terapiju';

  @override
  String get nextAppointment => 'Naredni termin';

  @override
  String get active => 'Aktivan';

  @override
  String get activate => 'Aktiviraj';

  @override
  String get deactivate => 'Deaktiviraj';

  @override
  String get confirmation => 'Potvrda';

  @override
  String get cancel => 'Otkaži';

  @override
  String get areYouSureDeactivate =>
      'Da li ste sigurni da želite deaktivirati pacijenta';

  @override
  String get areYouSureActivate =>
      'Da li ste sigurni da želite aktivirati pacijenta';

  @override
  String get patientDeactivatedSuccessfully => 'Pacijent uspješno deaktiviran';

  @override
  String get patientActivatedSuccessfully => 'Pacijent uspješno aktiviran';

  @override
  String get save => 'Sačuvaj';

  @override
  String get profileUpdated => 'Podaci profila su uspješno sačuvani.';

  @override
  String get selectBloodType => 'Izaberite krvnu grupu';

  @override
  String get selectGender => 'Izaberite pol';

  @override
  String get parameterOverview => 'Pregled parametara';

  @override
  String get lastUpdated => 'Zadnje ažurirano';

  @override
  String get noData => 'Nema podataka';

  @override
  String get todayAt => 'danas u';

  @override
  String get yesterdayAt => 'jučer u';

  @override
  String get bloodPressure => 'Krvni pritisak';

  @override
  String get heartRate => 'Otkucaji srca';

  @override
  String get heartRateVariability => 'Varijabilnost otkucaja srca';

  @override
  String get oxygenSaturation => 'Saturacija kisika';

  @override
  String get bodyTemperature => 'Tjelesna temperatura';

  @override
  String get navRecord => 'Karton';

  @override
  String get navCalendar => 'Kalendar';

  @override
  String get navReports => 'Izvještaji';

  @override
  String get navAlerts => 'Obavijesti';
}
