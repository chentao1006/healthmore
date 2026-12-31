<img alt="HealthMore" src="docs/branding/icon-readme.png" width="96" height="96">

# HealthMore - More Health Data

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md)

<!-- distribution-links:start -->
**Free download**

<a href="https://apps.apple.com/app/id6853467463"><img src="assets/badges/app-store.png" alt="Download on the App Store" width="135" height="40"></a> <a href="https://play.google.com/store/apps/details?id=com.ct106.healthmore"><img src="assets/badges/google-play.png" alt="Get it on Google Play" width="135" height="40"></a> <a href="https://healthmore.ct106.com/download/healthmore.apk?v=9"><img src="assets/badges/android-apk.svg" alt="Download Android APK" width="135" height="40"></a>

App Store under review · Google Play not yet available
<!-- distribution-links:end -->

**Version 1.0 is being prepared for release; store availability depends on review. The app works offline, collects no usage statistics, and uploads no health records.**

HealthMore collects no usage statistics and sends no health records or device identifiers to servers. The iOS and Google Play versions make no network requests. Only when you explicitly tap Check for updates in the direct Android APK does the app make an HTTPS GET request to https://healthmore.ct106.com/download/update_android.json, retrieving version information only. Ordinary server connection logs may contain your IP address and User-Agent. There is no background networking. Choosing to download a new version opens the system browser.

Update iOS and Google Play versions through their respective stores. In the direct Android APK version, you can manually check for updates in Settings; selecting a download opens the system browser. The check retrieves version information only. APK signing keys may differ between distribution channels, so continue updating through your original channel. Do not uninstall just to switch channels, because that may delete local records. Make an encrypted backup first.

The direct website APK 1.0 (build 9) includes 100 supplemental metrics. For supported system metrics, explicitly choose to save a new reading to Apple Health or Health Connect and grant write access for that type in the system permission prompt. The provider stores the new record without a duplicate app database entry. Edit or delete existing system records in the source health app. Supported structured record types require separate read authorization and are viewed on-device. There is no automatic write or network transmission.

Track the health metrics your system app misses. Manually log uric acid, creatinine, liver markers and blood lipids from lab reports. Optionally connect Apple Health or Health Connect to review supported existing measurements alongside your own records and long-term trends.

## Built for lab results and health checkups

- **100 additional lab metrics** — Browse 14 categories, including blood counts, liver and kidney function, lipids and inflammation. Search names or abbreviations, add custom metrics and enable system health to view the supported metrics on your platform.
- **Connect your health app** — System health data is off by default. Optionally connect Apple Health on iOS or iPadOS, or Health Connect on Android, grant access to supported metrics, and see your existing measurements alongside manual records.
- **History and trends** — Review day, week, month, half-year and year charts. Inspect and edit the original records.
- **Your data stays yours** — No account required. Store records locally, export an encrypted backup and manually merge it on another device. The app works entirely offline and sends no usage statistics. Enable App Lock in Settings to protect access to your records.
- **Dedicated export workspace** — Create PDF health reports, Markdown analysis documents, CSV, XLSX, JSON or PNG cards by date, metric and source, entirely on your device.
- **Recording reminders and notifications** — Set multiple local reminders per metric, with one-time or custom daily, weekly and monthly schedules. Tap a notification to open the metric’s recording entry point. Pause, enable, edit or delete reminders; no internet connection is required.

For personal recording only. Not medical diagnosis or treatment advice.

## Recording reminders and notifications

Add a reminder in a metric’s details, choose a date and time, and select once, every day or every N days, every week or every N weeks (choose weekdays), or every month or every N months (choose a day of the month). Repeating reminders can have an optional end date. Enable, pause, edit or delete each reminder; tapping its notification opens the metric’s recording entry point. Reminders are scheduled on the device without sending health data. iOS can only schedule a limited number of upcoming notifications for schedules not supported natively; open the app periodically to replenish them. On Android, delivery and exact timing depend on notification and exact-alarm permissions and system restrictions.

## Development and builds

- iOS / iPadOS 17+: open `ios/HealthMore.xcodeproj` in Xcode, select HealthMore and an iPhone or iPad simulator.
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
python3 scripts/build_healthmore_site.py
python3 scripts/test_website.py
```

- [Encrypted backups and exchange format (Chinese documentation)](docs/transfer.md)
- [Requirements and UI verification (Chinese documentation)](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)
- [Website](en/index.html) · [Guide](en/guide/index.html) · [Privacy](en/privacy/index.html) · [Support](en/support/index.html)

## Widgets and shortcuts

Each widget displays one metric. On iOS, touch and hold the widget and choose Edit Widget. On Android, select the metric when adding the widget. Add another widget for each additional metric. Tap a value for details or + to log. On Android, long-press the app icon. On iOS, search for HealthMore in Shortcuts to save or query local records. On iOS, Quick record takes a metric and value and saves a new reading at the current time without opening the app. It defaults to your preferred unit. Use Save measurement to specify a time.

After adding a widget, others may see the selected metric name, local readings and times. Widgets may show authorized system health readings through a limited on-device display preview, never copied into the local records database. App lock disables display and blocks shortcut reads and writes. Review how subsequent Shortcuts actions use results.
