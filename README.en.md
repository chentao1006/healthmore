<picture><source media="(prefers-color-scheme: dark)" srcset="docs/branding/icon-dark.png"><img alt="HealthSet" src="docs/branding/icon-light.png" width="96" height="96"></picture>

# HealthSet / HealthSet

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md)

**In development; not yet released in app stores. The app works offline, makes no network requests, and collects no usage statistics and uploads no health records.**

Track the health metrics your system app misses. Manually log uric acid, creatinine, liver markers and blood lipids from lab reports. Optionally connect Apple Health or Health Connect to review supported existing measurements alongside your own records and long-term trends.

## Built for lab results and health checkups

- **74 additional lab metrics** — Browse 12 categories, including blood counts, liver and kidney function, lipids and inflammation. Search names or abbreviations, add custom metrics and enable system health to view the supported metrics on your platform.
- **Connect your health app** — System health data is off by default. Optionally connect Apple Health on iOS or Health Connect on Android, grant access to supported metrics, and see your existing measurements alongside manual records.
- **History and trends** — Review day, week, month, half-year and year charts. Inspect and edit the original records.
- **Your data stays yours** — No account required. Store records locally, export an encrypted backup and manually merge it on another device. The app works entirely offline and sends no usage statistics. Enable App Lock in Settings to protect access to your records.

For personal recording only. Not medical diagnosis or treatment advice.

## Development and builds

- iOS 17+: open `ios/HealthSet.xcodeproj` in Xcode, select HealthSet and an iPhone simulator.
- Android 10+: open `android/` in Android Studio. JDK 17 and Android SDK 36 are required.

```sh
cd android
./gradlew assembleDebug
```

## Testing and data conventions

Measurements keep the original value and unit; the canonical value is the original value multiplied by the conversion factor. Imports merge without overwriting; automatic sync is not supported.

```sh
swift scripts/generate.swift
python3 scripts/test_catalog.py
python3 scripts/test_localizations.py
python3 scripts/build_healthset_site.py
python3 scripts/test_website.py
```

- [Encrypted backups and exchange format (Chinese documentation)](docs/transfer.md)
- [Requirements and UI verification (Chinese documentation)](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)
- [Website](en/index.html) · [Guide](en/guide/index.html) · [Privacy](en/privacy/index.html) · [Support](en/support/index.html)
