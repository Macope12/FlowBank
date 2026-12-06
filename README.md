FlowBank

Gör saker → tjäna mynt → köp belöningar → fortsätt utvecklas.

En motivationsapp i Flutter. Version 1 sparar all data lokalt på enheten (inget konto, ingen server).

Kom igång
Installera Flutter: https://docs.flutter.dev/get-started/install
Skapa ett tomt Flutter-projekt (ger dig android/ och ios/-mapparna):
bash
flutter create flowbank
cd flowbank
Ersätt/lägg till filerna från det här repot:
pubspec.yaml (ersätt)
hela mappen lib/ (ersätt)
mappen test/ (ersätt)
Hämta paket och starta:
bash
flutter pub get
flutter run          # telefon eller emulator
flutter run -d chrome   # snabbtest i webbläsaren
Kör testerna för mynt-, XP- och streaklogiken:
bash
flutter test
Struktur
Fil	Innehåll
lib/models.dart	Goal, Completion, Reward, Tx
lib/store.dart	All logik: mynt, XP, nivåer, streaks, statistik, lagring
lib/theme.dart	Färger, ljust/mörkt tema
lib/widgets.dart	Kort, knappar, framstegsring, animationer
lib/forms.dart	Formulär för mål, belöningar och Planera dagen
lib/onboarding.dart	Välkomstflödet
lib/today_page.dart, bank_page.dart, stats_page.dart, profile_page.dart	De fyra flikarna
Hur myntsystemet fungerar
Saldot är aldrig ett värde som sparas för sig. Det räknas ut från transaktionshistoriken.
Ett mål kan bara slutföras en gång per planerad dag.
Inlösen nekas om saldot inte räcker. Saldot kan aldrig bli negativt.
Ångra slutförande skapar en completion_reversal-transaktion.
7 slutföranden i rad på ett återkommande mål ger 5 bonusmynt, en gång per milstolpe.
Det som inte är med i version 1

Följande är medvetet inte inbyggt, för att inget ska vara låtsasfunktioner:

Firebase (inloggning och synkronisering). Kräver ditt eget Firebase-projekt och flutterfire configure. Datalagret är samlat i AppStore, så det är där Firestore kopplas in.
Schemalagda notiser. Kräver paketet flutter_local_notifications samt Android/iOS-behörigheter.
Röstinmatning. Kräver paketet speech_to_text samt mikrofonbehörighet.
Vänner, utmaningar och premium.
Appikon och Inter-typsnitt. Appen använder systemets typsnitt tills du lägger till Inter i pubspec.yaml.
