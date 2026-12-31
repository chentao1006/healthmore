<img alt="HealthMore" src="docs/branding/icon-readme.png" width="96" height="96">

# HealthMore - Diario di salute

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md)

<!-- distribution-links:start -->
**Download gratuito**

<a href="https://apps.apple.com/app/id6853467463"><img src="assets/badges/app-store-it.svg" alt="Scarica su App Store" width="120" height="40"></a> <a href="https://play.google.com/store/apps/details?id=com.ct106.healthmore"><img src="assets/badges/google-play-it.png" alt="Disponibile su Google Play" width="135" height="40"></a> <a href="https://healthmore.ct106.com/download/healthmore.apk?v=9"><img src="assets/badges/android-apk.svg" alt="Scarica APK Android" width="135" height="40"></a>

App Store in revisione · Google Play non ancora disponibile
<!-- distribution-links:end -->

**La versione 1.0 è in preparazione; la disponibilità negli store dipende dalla revisione. L’app funziona offline, non raccoglie statistiche di utilizzo e non carica record sanitari.**

HealthMore non raccoglie statistiche di utilizzo e non invia record sanitari o identificativi del dispositivo a server. Le versioni iOS e Google Play non effettuano richieste di rete. Solo quando tocchi esplicitamente Verifica aggiornamenti nell’APK Android diretto, l’app invia una richiesta HTTPS GET a https://healthmore.ct106.com/download/update_android.json per recuperare esclusivamente informazioni sulla versione. I normali registri di connessione del server possono contenere indirizzo IP e User-Agent. Non vi è attività di rete in background. Scegliendo di scaricare una nuova versione si apre il browser di sistema.

Aggiorna le versioni iOS e Google Play tramite i rispettivi store. Nell’APK Android diretto puoi verificare manualmente gli aggiornamenti nelle impostazioni; selezionando un download si apre il browser di sistema. Il controllo recupera solo informazioni sulla versione. Le chiavi di firma APK possono differire tra canali di distribuzione: continua ad aggiornare tramite il canale originale. Non disinstallare l’app solo per cambiare canale, perché potresti eliminare i record locali. Crea prima un backup crittografato.

L’APK 1.0 (build 9) del sito ufficiale include 100 indicatori integrativi. Per gli indicatori di sistema supportati, scegli esplicitamente di salvare una nuova misurazione in Salute di Apple o Health Connect e concedi l’accesso in scrittura per quel tipo di dati nel messaggio di autorizzazione del sistema. Il fornitore memorizza il nuovo record senza duplicarlo nel database dell’app. Modifica o elimina i record di sistema esistenti nell’app sanitaria di origine. I tipi di record strutturati supportati richiedono autorizzazioni di lettura separate e sono visualizzati sul dispositivo. Non vi sono scritture automatiche né trasmissioni via rete.

Completa il tuo diario della salute. Registra manualmente acido urico, creatinina, marcatori epatici e lipidi del sangue dai referti di laboratorio. Collega facoltativamente Salute di Apple o Health Connect per consultare le misurazioni supportate già presenti insieme ai tuoi record e alle tendenze nel tempo.

## Pensato per esami di laboratorio e controlli di salute

- **100 indicatori integrativi di laboratorio** — Esplora 14 categorie, tra cui emocromo, funzionalità epatica e renale, lipidi e infiammazione. Cerca nomi o abbreviazioni, aggiungi indicatori personalizzati e attiva i dati sanitari di sistema per vedere quelli supportati dalla tua piattaforma.
- **Collega la tua app Salute** — I dati sanitari di sistema sono disattivati per impostazione predefinita. Collega facoltativamente Salute di Apple su iOS o iPadOS, oppure Health Connect su Android, autorizza gli indicatori supportati e visualizza le misurazioni esistenti insieme a quelle inserite manualmente.
- **Cronologia e tendenze** — Consulta grafici giornalieri, settimanali, mensili, semestrali e annuali. Esamina i record originali e modifica quelli locali.
- **I tuoi dati restano tuoi** — Nessun account richiesto. Conserva i record in locale, esporta un backup crittografato e uniscilo manualmente su un altro dispositivo. L’app funziona interamente offline e non invia statistiche di utilizzo. Attiva il blocco app nelle impostazioni per proteggere l’accesso ai record.
- **Area dedicata alle esportazioni** — Crea report sanitari PDF, documenti di analisi Markdown, CSV, XLSX, JSON o schede PNG per data, indicatore e fonte, interamente sul dispositivo.
- **Promemoria di registrazione e notifiche** — Imposta più promemoria locali per ciascun indicatore, una tantum o con frequenza giornaliera, settimanale e mensile personalizzata. Tocca una notifica per aprire la schermata di registrazione. Sospendi, attiva, modifica o elimina i promemoria, senza connessione a Internet.

Solo per registrazione personale. Non costituisce diagnosi o consiglio terapeutico.

## Promemoria di registrazione e notifiche

Aggiungi un promemoria nei dettagli di un indicatore, scegli data e ora e seleziona una sola volta, ogni giorno o ogni N giorni, ogni settimana o ogni N settimane (scegli i giorni della settimana), ogni mese o ogni N mesi (scegli il giorno del mese). I promemoria ricorrenti possono avere una data di fine facoltativa. Attiva, sospendi, modifica o elimina ciascun promemoria; toccando una notifica si apre la schermata di registrazione. I promemoria sono programmati sul dispositivo senza inviare dati sanitari. Per le ricorrenze non supportate in modo nativo, iOS può programmare solo un numero limitato di notifiche future; apri periodicamente l’app per programmarne altre. Su Android, la consegna e la precisione dell’orario dipendono dalle autorizzazioni per notifiche e allarmi esatti e dalle restrizioni di sistema.

## Sviluppo e compilazione

- iOS / iPadOS 17+: apri `ios/HealthMore.xcodeproj` in Xcode, seleziona HealthMore e un simulatore iPhone o iPad.
- Android 10+: apri `android/` in Android Studio. Sono necessari JDK 17 e Android SDK 36.

```sh
cd android
./gradlew assembleDebug
```

## Test e convenzioni sui dati

Le misurazioni conservano valore e unità originali; il valore canonico è il valore originale moltiplicato per il fattore di conversione. Le importazioni uniscono i dati senza sovrascriverli; la sincronizzazione automatica non è supportata.

```sh
swift scripts/generate.swift
python3 scripts/test_catalog.py
python3 scripts/test_localizations.py
python3 scripts/build_healthmore_site.py
python3 scripts/test_website.py
```

- [Backup crittografati e formato di scambio (documentazione in cinese)](docs/transfer.md)
- [Requisiti e verifica dell’interfaccia (documentazione in cinese)](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)
- [Website](it/index.html) · [Guida](it/guide/index.html) · [Privacy](it/privacy/index.html) · [Assistenza](it/support/index.html)

## Widget e scorciatoie

Ogni widget mostra un indicatore. Su iOS, tieni premuto il widget e scegli Modifica widget. Su Android, seleziona l’indicatore quando aggiungi il widget. Aggiungi un altro widget per ogni indicatore. Tocca un valore per visualizzare i dettagli oppure + per registrare. Su Android, tieni premuta l’icona dell’app. Su iOS, cerca HealthMore in Comandi Rapidi per salvare o consultare i record locali. Su iOS, Registrazione rapida riceve un indicatore e un valore e salva una nuova misurazione all’ora corrente senza aprire l’app. Usa per impostazione predefinita la tua unità preferita. Con Salva misurazione puoi specificare un orario.

Dopo aver aggiunto un widget, altre persone potrebbero vedere il nome dell’indicatore selezionato, le misurazioni locali e gli orari. I widget possono mostrare misurazioni sanitarie di sistema autorizzate tramite un’anteprima limitata sul dispositivo, mai copiata nel database dei record locali. Il blocco dell’app disattiva la visualizzazione e impedisce letture e scritture tramite scorciatoie. Controlla in che modo le azioni successive di Comandi Rapidi usano i risultati.
