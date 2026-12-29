<picture><source media="(prefers-color-scheme: dark)" srcset="docs/branding/icon-dark.png"><img alt="HealthMore" src="docs/branding/icon-light.png" width="96" height="96"></picture>

# HealthMore

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md)

**Version 1.0 wird zur Veröffentlichung vorbereitet; die Verfügbarkeit hängt von der Store-Prüfung ab. Die App funktioniert offline, stellt keine Netzwerkanfragen und erfasst keine Nutzungsstatistiken und lädt keine Gesundheitsdaten hoch.**

Ergänze die Werte, die deiner Gesundheits-App fehlen. Erfasse Harnsäure, Kreatinin, Leberwerte und Blutfette aus Laborbefunden manuell. Verbinde auf Wunsch Apple Health oder Health Connect, um unterstützte vorhandene Messungen zusammen mit deinen eigenen Einträgen und Langzeittrends anzusehen.

## Für Laborwerte und Vorsorgebefunde

- **74 ergänzende Laborwerte** — Durchsuche 12 Kategorien wie Blutbild, Leber- und Nierenwerte, Blutfette und Entzündung nach Namen oder Abkürzungen. Lege eigene Messgrößen an und aktiviere System-Gesundheitsdaten, um unterstützte Werte auf deiner Plattform anzuzeigen.
- **Gesundheits-App verbinden** — System-Gesundheitsdaten sind standardmäßig ausgeblendet. Verbinde optional Apple Health auf iOS oder Health Connect auf Android. Nach deiner Freigabe siehst du unterstützte vorhandene Messungen zusammen mit deinen manuellen Einträgen.
- **Verlauf und Trends** — Zeige Tages-, Wochen-, Monats-, Halbjahres- und Jahresdiagramme an. Einzelne Messungen lassen sich prüfen und bearbeiten.
- **Deine Daten bleiben bei dir** — Kein Konto erforderlich. Daten lokal speichern, verschlüsselte Sicherungen exportieren und auf einem anderen Gerät manuell zusammenführen. Die App funktioniert vollständig offline und sendet keine Nutzungsstatistiken. Aktiviere die App-Sperre in den Einstellungen, um den Zugriff auf deine Einträge zu schützen.
- **Eigener Exportbereich** — Erstelle PDF-Gesundheitsberichte, Markdown-Analysedokumente, CSV-, XLSX-, JSON-Dateien oder PNG-Karten nach Zeitraum, Messgröße und Quelle – vollständig auf deinem Gerät.

Nur zur persönlichen Aufzeichnung; keine Diagnose oder Behandlungsempfehlung.

## Entwicklung und Build

- iOS 17+: `ios/HealthMore.xcodeproj` in Xcode öffnen, HealthMore und einen iPhone-Simulator auswählen.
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

Aktiviere die Anzeige auf dem Startbildschirm. Jedes Widget zeigt eine Messgröße. Halte unter iOS das Widget gedrückt und bearbeite es. Unter Android wählst du die Messgröße beim Hinzufügen. Füge für jede weitere Messgröße ein Widget hinzu. Tippe für Details auf den Wert und zur Eingabe auf +. Halte unter Android das App-Symbol gedrückt. Suche unter iOS in Kurzbefehle nach HealthMore, um lokale Werte zu speichern oder abzufragen. Unter iOS speichert der Schnelleintrag Messgröße und Wert zur aktuellen Uhrzeit, ohne die App zu öffnen. Standardmäßig gilt die bevorzugte Einheit. Beim Speichern einer Messung lässt sich auch die Uhrzeit angeben.

Die Anzeige ist standardmäßig aus. Bei Aktivierung können andere Namen, lokale Messwerte und Zeiten sehen. Systemgesundheitsdaten bleiben ausgeblendet. Die App-Sperre deaktiviert die Anzeige und sperrt Lese- und Schreibzugriffe über Kurzbefehle. Prüfe, wie Folgeaktionen die Ergebnisse nutzen.
