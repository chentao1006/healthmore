<img alt="HealthMore" src="docs/branding/icon-readme.png" width="96" height="96">

# HealthMore - Gesundheitswerte

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md)

<!-- distribution-links:start -->
**Kostenloser Download**

<a href="https://apps.apple.com/app/id6853467463"><img src="assets/badges/app-store-de.svg" alt="Im App Store laden" width="120" height="40"></a> <a href="https://play.google.com/store/apps/details?id=com.ct106.healthmore"><img src="assets/badges/google-play-de.png" alt="Jetzt bei Google Play" width="135" height="40"></a> <a href="https://healthmore.ct106.com/download/healthmore.apk?v=9"><img src="assets/badges/android-apk.svg" alt="Android-APK herunterladen" width="135" height="40"></a>

App Store in Prüfung · Google Play noch nicht verfügbar
<!-- distribution-links:end -->

**Version 1.0 wird zur Veröffentlichung vorbereitet; die Verfügbarkeit hängt von der Store-Prüfung ab. Die App funktioniert offline, erfasst keine Nutzungsstatistiken und lädt keine Gesundheitsdaten hoch.**

HealthMore erfasst keine Nutzungsstatistiken und übermittelt weder Gesundheitsdaten noch Gerätekennungen an Server. Die iOS- und Google-Play-Versionen stellen keine Netzwerkanfragen. Nur wenn du in der Android-APK von der Website ausdrücklich „Auf Updates prüfen“ auswählst, sendet die App eine HTTPS-GET-Anfrage an https://healthmore.ct106.com/download/update_android.json und ruft ausschließlich Versionsinformationen ab. Übliche Server-Verbindungsprotokolle können IP-Adresse und User-Agent enthalten. Es gibt keine Netzwerkzugriffe im Hintergrund. Wenn du eine neue Version herunterladen möchtest, öffnet sich der Systembrowser.

Aktualisiere iOS- und Google-Play-Versionen über den jeweiligen Store. In der Android-APK von der Website kannst du in den Einstellungen manuell nach Updates suchen; der Download öffnet den Systembrowser. Die Prüfung ruft ausschließlich Versionsinformationen ab. APK-Signaturen können sich je nach Vertriebskanal unterscheiden. Aktualisiere deshalb weiterhin über deinen ursprünglichen Kanal. Deinstalliere die App nicht nur zum Kanalwechsel, da dabei lokale Daten verloren gehen können. Erstelle zuerst eine verschlüsselte Sicherung.

Die Website-APK 1.0 (Build 9) enthält 100 ergänzende Messwerte. Bei unterstützten Systemwerten kannst du ausdrücklich einen neuen Messwert in Apple Health oder Health Connect speichern und die Schreibberechtigung für den jeweiligen Typ erteilen. Der Anbieter speichert den Eintrag; keine doppelte Kopie in der App-Datenbank. Bearbeite oder lösche bestehende Systemeinträge in der ursprünglichen Gesundheits-App. Strukturierte Einträge benötigen eigene Leseberechtigungen und werden nur auf unterstützten Geräten lokal angesehen. Kein automatischer Schreibzugriff, keine Netzwerkübertragung.

Ergänze die Werte, die deiner Gesundheits-App fehlen. Erfasse Harnsäure, Kreatinin, Leberwerte und Blutfette aus Laborbefunden manuell. Verbinde auf Wunsch Apple Health oder Health Connect, um unterstützte vorhandene Messungen zusammen mit deinen eigenen Einträgen und Langzeittrends anzusehen.

## Für Laborwerte und Vorsorgebefunde

- **100 ergänzende Laborwerte** — Durchsuche 14 Kategorien wie Blutbild, Leber- und Nierenwerte, Blutfette und Entzündung nach Namen oder Abkürzungen. Lege eigene Messgrößen an und aktiviere System-Gesundheitsdaten, um unterstützte Werte auf deiner Plattform anzuzeigen.
- **Gesundheits-App verbinden** — System-Gesundheitsdaten sind standardmäßig ausgeblendet. Verbinde optional Apple Health auf iOS / iPadOS oder Health Connect auf Android. Nach deiner Freigabe siehst du unterstützte vorhandene Messungen zusammen mit deinen manuellen Einträgen.
- **Verlauf und Trends** — Zeige Tages-, Wochen-, Monats-, Halbjahres- und Jahresdiagramme an. Einzelne Messungen lassen sich prüfen und bearbeiten.
- **Deine Daten bleiben bei dir** — Kein Konto erforderlich. Daten lokal speichern, verschlüsselte Sicherungen exportieren und auf einem anderen Gerät manuell zusammenführen. Die App funktioniert vollständig offline und sendet keine Nutzungsstatistiken. Aktiviere die App-Sperre in den Einstellungen, um den Zugriff auf deine Einträge zu schützen.
- **Eigener Exportbereich** — Erstelle PDF-Gesundheitsberichte, Markdown-Analysedokumente, CSV-, XLSX-, JSON-Dateien oder PNG-Karten nach Zeitraum, Messgröße und Quelle – vollständig auf deinem Gerät.
- **Erinnerungen und Benachrichtigungen** — Lege mehrere lokale Erinnerungstermine pro Messgröße fest, einmalig oder mit eigenen täglichen, wöchentlichen und monatlichen Wiederholungen. Tippe auf die Benachrichtigung, um die Aufzeichnung zu öffnen. Erinnerungen lassen sich pausieren, aktivieren, bearbeiten oder löschen, ohne Internetverbindung.

Nur zur persönlichen Aufzeichnung; keine Diagnose oder Behandlungsempfehlung.

## Erinnerungen und Benachrichtigungen

Füge in der Detailansicht einer Messgröße eine Erinnerung mit Datum und Uhrzeit hinzu: einmalig, täglich oder alle N Tage, wöchentlich oder alle N Wochen (Wochentage auswählen), monatlich oder alle N Monate (Monatstag auswählen). Wiederholungen können ein optionales Enddatum haben. Aktiviere, pausiere, bearbeite oder lösche jede Erinnerung einzeln; ein Tippen auf die Benachrichtigung öffnet die Aufzeichnung der Messgröße. Die Planung erfolgt lokal, ohne Gesundheitsdaten zu übertragen. iOS kann bei nicht nativ unterstützten Wiederholungen nur begrenzt viele künftige Benachrichtigungen planen; öffne die App regelmäßig, um weitere zu planen. Unter Android hängen Zustellung und genaue Uhrzeit von Benachrichtigungs- und Alarmberechtigungen sowie Systembeschränkungen ab.

## Entwicklung und Build

- iOS / iPadOS 17+: `ios/HealthMore.xcodeproj` in Xcode öffnen, HealthMore und einen iPhone- oder iPad-Simulator auswählen.
- Android 10+: `android/` in Android Studio öffnen; JDK 17 und Android SDK 36 werden benötigt.

```sh
cd android
./gradlew assembleDebug
```

## Tests und Datenkonventionen

Messungen behalten Originalwert und Einheit; der Standardwert entspricht dem Originalwert mal Umrechnungsfaktor. Import führt Daten zusammen, ohne bestehende Einträge zu überschreiben; keine automatische Synchronisierung.

```sh
swift scripts/generate.swift
python3 scripts/test_catalog.py
python3 scripts/test_localizations.py
python3 scripts/build_healthmore_site.py
python3 scripts/test_website.py
```

- [Verschlüsselte Sicherung und Austauschformat (chinesische Dokumentation)](docs/transfer.md)
- [Anforderungen und UI-Prüfung (chinesische Dokumentation)](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)
- [Website](de/index.html) · [Anleitung](de/guide/index.html) · [Datenschutz](de/privacy/index.html) · [Support](de/support/index.html)

## Widgets und Kurzbefehle

Jedes Widget zeigt eine Messgröße. Halte unter iOS das Widget gedrückt und bearbeite es. Unter Android wählst du die Messgröße beim Hinzufügen. Füge für jede weitere Messgröße ein Widget hinzu. Tippe für Details auf den Wert und zur Eingabe auf +. Halte unter Android das App-Symbol gedrückt. Suche unter iOS in Kurzbefehle nach HealthMore, um lokale Werte zu speichern oder abzufragen. Unter iOS speichert der Schnelleintrag Messgröße und Wert zur aktuellen Uhrzeit, ohne die App zu öffnen. Standardmäßig gilt die bevorzugte Einheit. Beim Speichern einer Messung lässt sich auch die Uhrzeit angeben.

Nach dem Hinzufügen eines Widgets können andere den Namen der gewählten Messgröße, lokale Messwerte und Zeiten sehen. Autorisierte Systemgesundheitsdaten können als begrenzte lokale Anzeigevorschau erscheinen, ohne in der lokalen Datensatzdatenbank gespeichert zu werden. Die App-Sperre deaktiviert die Anzeige und sperrt Lese- und Schreibzugriffe über Kurzbefehle. Prüfe, wie Folgeaktionen die Ergebnisse nutzen.
