<img alt="HealthMore" src="docs/branding/icon-readme.png" width="96" height="96">

# HealthMore - 健康記録をもっと

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md)

<!-- distribution-links:start -->
**無料ダウンロード**

<a href="https://apps.apple.com/app/id6853467463"><img src="assets/badges/app-store-ja.svg" alt="App Store からダウンロード" width="109" height="40"></a> <a href="https://play.google.com/store/apps/details?id=com.ct106.healthmore"><img src="assets/badges/google-play-ja.png" alt="Google Play で手に入れよう" width="135" height="40"></a> <a href="https://healthmore.ct106.com/download/healthmore.apk?v=9"><img src="assets/badges/android-apk.svg" alt="Android APK をダウンロード" width="135" height="40"></a>

App Store 審査中 · Google Play 未公開
<!-- distribution-links:end -->

**バージョン1.0はリリース準備中です。ストアでの公開は審査結果によります。オフラインで利用でき、利用統計の収集や健康記録の送信は行いません。**

HealthMoreは利用統計を収集せず、健康記録や端末識別子をサーバーへ送信しません。iOS版とGoogle Play版から通信は行いません。公式サイトのAndroid APK版のみ、ユーザーが「アップデートを確認」を明示的に選択したときに https://healthmore.ct106.com/download/update_android.json へHTTPS GETリクエストを送り、バージョン情報だけを取得します。通常のサーバー接続ログにはIPアドレスやUser-Agentが含まれる場合があります。バックグラウンド通信はありません。新しい版のダウンロードを選ぶとシステムブラウザーが開きます。

iOS版とGoogle Play版は各ストアで更新してください。公式サイトのAndroid APK版では設定から手動でアップデートを確認し、ダウンロードを選ぶとシステムブラウザーが開きます。確認ではバージョン情報だけを取得します。配布経路によってAPKの署名が異なる場合があります。最初にインストールした経路で更新を続けてください。経路を切り替えるためのアンインストールは端末内の記録が失われるおそれがあるので避け、先に暗号化バックアップを作成してください。

公式サイト APK 1.0（ビルド9）は補足項目 100 種類に対応します。対応するシステム項目で新しい測定値を Apple ヘルスケアまたは Health Connect に保存することを明示的に選び、OS の権限画面でその種類の書き込みを許可できます。元の健康アプリが保存し、別途アプリのデータベースに複製しません。既存記録の変更・削除は元の健康アプリで行ってください。構造化記録は種類ごとに別途読み取りを許可し、対応する端末で閲覧します。自動書き込みやネット送信は行いません。

標準の健康アプリで記録しにくい検査項目も。 尿酸、クレアチニン、肝機能、脂質などの健診・検査値を手動で記録。Apple ヘルスケアまたは Health Connect に接続すると、対応する既存記録と合わせて長期的な推移を確認できます。

## 健診・血液検査の結果を記録

- **100 種類の補足検査項目** — 血算、肝機能、腎機能、脂質、炎症など12の分類から、名称や略語で検査項目を検索できます。独自の項目を追加でき、システムの健康データを有効にすれば対応する項目も表示できます。
- **標準の健康アプリに接続** — システムの健康データは初期状態で非表示です。 iOS / iPadOS の Apple ヘルスケアまたは Android の Health Connect に任意で接続し、許可した対応項目の既存記録を手動の記録と合わせて表示します。
- **履歴とグラフ** — 日・週・月・半年・年のグラフを表示。個別の記録も確認・編集できます。
- **データは自分の手元に** — アカウント不要。端末内に記録し、暗号化バックアップを手動で別の端末に統合できます。 アプリは完全にオフラインで利用でき、利用統計を送信しません。 設定のアプリロックを有効にして、記録を他人に見られないようにできます。
- **データの書き出し** — 日付、項目、データの取得元を選び、PDF 健康レポート、Markdown 分析文書、CSV、XLSX、JSON、PNG カードを端末内で作成できます。
- **記録リマインダーと通知** — 項目ごとに複数のローカルリマインダーを設定できます。単発、日・週・月ごとの繰り返しに対応し、通知をタップすると対象項目の記録画面を開けます。停止・再開・編集・削除が可能で、ネット接続は不要です。

個人記録用です。診断や治療の助言は行いません。

## 記録リマインダーと通知

項目の詳細画面でリマインダーを追加し、日時を設定します。単発、毎日または N 日ごと、毎週または N 週ごと（曜日を選択）、毎月または N か月ごと（日付を選択）に対応し、繰り返しの終了日も設定できます。個別に停止・再開・編集・削除でき、通知をタップすると対象項目の記録画面を開きます。通知は端末内で予約され、健康データは送信しません。iOS でシステムが直接対応しない繰り返しは事前に予約できる件数が限られるため、定期的にアプリを開いて追加予約してください。Android では通知と正確な時刻の配信が権限やシステム制限に左右されます。

## 開発・ビルド

- iOS / iPadOS 17 以降：Xcode で `ios/HealthMore.xcodeproj` を開き、HealthMore と iPhone または iPad シミュレーターを選択。
- Android 10 以降：Android Studio で `android/` を開きます。JDK 17 と Android SDK 36 が必要。

```sh
cd android
./gradlew assembleDebug
```

## テストとデータ仕様

測定値は元の値と単位を保持し、標準値は元の値に係数を掛けたものです。インポートは既存記録を上書きしません。自動同期は未対応。

```sh
swift scripts/generate.swift
python3 scripts/test_catalog.py
python3 scripts/test_localizations.py
python3 scripts/build_healthmore_site.py
python3 scripts/test_website.py
```

- [暗号化バックアップと交換形式（中国語）](docs/transfer.md)
- [要件と UI 検証（中国語）](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)
- [Website](ja/index.html) · [使い方](ja/guide/index.html) · [プライバシー](ja/privacy/index.html) · [サポート](ja/support/index.html)

## ウィジェットとショートカット

ウィジェットごとに1項目を表示します。iOSでは長押ししてウィジェットを編集し、Androidでは追加時に項目を選びます。複数の項目にはウィジェットを追加します。数値で詳細、＋で入力を開きます。Androidはアイコンを長押し、iOSはショートカットでHealthMoreを検索すると端末内の記録を保存・検索できます。iOSのクイック記録では項目と値を指定すると、アプリを開かずに現在時刻で記録を追加できます。単位は既定で選択済みの単位を使います。測定時刻を指定して保存することもできます。

ウィジェットを追加すると他の人に選んだ項目名、端末内の測定値と時刻が見える場合があります。許可されたシステムの健康データも端末上の限定的な表示用プレビューとして表示し、ローカル記録には保存しません。アプリロックで表示とショートカットの読み書きが無効になります。後続のアクションによる結果の利用にご注意ください。
