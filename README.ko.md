<img alt="HealthMore" src="docs/branding/icon-readme.png" width="96" height="96">

# HealthMore - 건강 기록 더하기

[简体中文](README.md) · [繁體中文](README.zh-Hant.md) · [English](README.en.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md) · [Italiano](README.it.md)

<!-- distribution-links:start -->
**무료 다운로드**

<a href="https://apps.apple.com/app/id6853467463"><img src="assets/badges/app-store-ko.svg" alt="App Store에서 다운로드" width="130" height="40"></a> <a href="https://play.google.com/store/apps/details?id=com.ct106.healthmore"><img src="assets/badges/google-play-ko.png" alt="Google Play에서 다운로드" width="135" height="40"></a> <a href="https://healthmore.ct106.com/download/healthmore.apk?v=9"><img src="assets/badges/android-apk.svg" alt="Android APK 다운로드" width="135" height="40"></a>

App Store 심사 중 · Google Play 출시 전
<!-- distribution-links:end -->

**버전 1.0 출시를 준비 중이며 스토어 공개 여부는 심사 결과에 따릅니다. 오프라인에서 사용할 수 있으며 사용 통계를 수집하거나 건강 기록을 업로드하지 않습니다.**

HealthMore은 사용 통계를 수집하지 않고 건강 기록이나 기기 식별자를 서버로 전송하지 않습니다. iOS 및 Google Play 버전은 네트워크 요청을 하지 않습니다. 공식 웹사이트의 Android APK 버전에서 사용자가 직접 업데이트 확인을 선택할 때만 https://healthmore.ct106.com/download/update_android.json 으로 HTTPS GET 요청을 보내 버전 정보만 가져옵니다. 일반 서버 연결 로그에는 IP 주소와 User-Agent가 포함될 수 있습니다. 백그라운드 네트워크 연결은 없습니다. 새 버전 다운로드를 선택하면 시스템 브라우저가 열립니다.

iOS와 Google Play 버전은 각 스토어에서 업데이트하세요. 공식 웹사이트 Android APK 버전은 설정에서 수동으로 업데이트를 확인하고 다운로드를 선택하면 시스템 브라우저가 열립니다. 확인은 버전 정보만 가져옵니다. 배포 경로에 따라 APK 서명이 다를 수 있으므로 처음 설치한 경로를 계속 이용하세요. 경로를 바꾸기 위해 앱을 삭제하면 로컬 기록을 잃을 수 있으니 먼저 암호화된 백업을 만들고 앱 삭제를 피하세요.

웹사이트 APK 1.0(빌드 9)은 보충 지표 100개를 지원합니다. 지원되는 시스템 지표에서 새 기록을 Apple 건강 또는 Health Connect에 명시적으로 저장하는 기능을 제공합니다. 운영체제 권한 화면에서 해당 유형의 쓰기를 허용하세요. 원래 플랫폼이 저장하며 앱 데이터베이스에 중복 저장하지 않습니다. 기존 시스템 기록의 편집·삭제는 원래 건강 앱에서 진행하세요. 구조화 기록은 유형별 읽기 권한을 별도로 허용하고 지원 기기에서 확인합니다. 자동 쓰기 및 네트워크 전송은 없습니다.

기본 건강 앱이 놓친 지표까지 기록하세요. 요산, 크레아티닌, 간 기능, 혈중 지질 등의 검사 결과를 직접 기록하세요. Apple 건강 또는 Health Connect에 연결하여 지원되는 기존 측정값과 수동 기록을 함께 보고 장기 추세를 확인할 수 있습니다.

## 건강검진과 검사 결과를 위한 기록

- **100개 보충 검사 지표** — 혈구 검사, 간·신장 기능, 지질, 염증 등 12개 분류에서 이름이나 약어로 검색할 수 있습니다. 사용자 지정 지표도 추가할 수 있으며 시스템 건강 데이터를 켜면 해당 플랫폼에서 지원되는 지표도 볼 수 있습니다.
- **건강 앱에 연결** — 시스템 건강 데이터 표시는 기본적으로 꺼져 있습니다. iOS / iPadOS의 Apple 건강 또는 Android의 Health Connect에 선택적으로 연결하고, 허용한 지원 지표를 기존 기록과 함께 확인할 수 있습니다.
- **기록과 추세** — 일·주·월·반년·연간 차트를 확인하고 원본 기록을 조회하거나 수정합니다.
- **내 데이터는 내 손에** — 계정 없이 기기에 저장합니다. 암호화 백업을 내보내 다른 기기에서 수동으로 병합할 수 있습니다. 앱은 완전히 오프라인으로 작동하며 사용 통계를 전송하지 않습니다. 설정에서 앱 잠금을 켜 기록에 대한 접근을 보호할 수 있습니다.
- **독립 내보내기** — 시간, 지표 및 출처를 선택해 PDF 건강 보고서, Markdown 분석 문서, CSV, XLSX, JSON 또는 PNG 카드를 기기에서 생성할 수 있습니다.
- **기록 알림 및 리마인더** — 지표마다 여러 로컬 기록 알림을 설정하고 일회성 또는 일·주·월 단위 반복을 지정하세요. 알림을 탭하면 해당 지표의 기록 화면을 열 수 있습니다. 알림을 중지·활성화·편집·삭제할 수 있으며 인터넷 연결이 필요하지 않습니다.

개인 기록용입니다. 의학적 진단이나 치료 조언을 제공하지 않습니다.

## 기록 알림 및 리마인더

지표 상세 화면에서 알림을 추가하고 날짜와 시간을 지정하세요. 일회성, 매일 또는 N일마다, 매주 또는 N주마다(요일 선택), 매월 또는 N개월마다(날짜 선택) 반복할 수 있으며 반복 종료 날짜도 선택할 수 있습니다. 개별 알림을 활성화·중지·편집·삭제하고 알림을 탭해 해당 기록 화면을 엽니다. 알림은 기기에서 예약하며 건강 데이터를 전송하지 않습니다. iOS에서 시스템이 직접 지원하지 않는 반복은 미리 예약할 수 있는 알림 수가 제한되므로 주기적으로 앱을 열어 추가 예약하세요. Android 알림 및 정확한 시간에 전달되는지는 알림·정확한 알람 권한과 시스템 제한에 따라 달라집니다.

## 개발 및 빌드

- iOS / iPadOS 17+: Xcode에서 `ios/HealthMore.xcodeproj`를 열어 HealthMore 및 iPhone 또는 iPad 시뮬레이터를 선택합니다.
- Android 10+: Android Studio에서 `android/`를 엽니다. JDK 17과 Android SDK 36이 필요합니다.

```sh
cd android
./gradlew assembleDebug
```

## 테스트 및 데이터 규약

원래 측정값과 단위를 유지하며 표준값은 원래 값에 변환 계수를 곱한 값입니다. 가져오기는 기존 기록을 덮어쓰지 않으며 자동 동기화는 지원하지 않습니다.

```sh
swift scripts/generate.swift
python3 scripts/test_catalog.py
python3 scripts/test_localizations.py
python3 scripts/build_healthmore_site.py
python3 scripts/test_website.py
```

- [암호화 백업 및 교환 형식(중국어)](docs/transfer.md)
- [요구사항 및 UI 검증(중국어)](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)
- [Website](ko/index.html) · [사용 안내](ko/guide/index.html) · [개인정보 처리방침](ko/privacy/index.html) · [지원](ko/support/index.html)

## 위젯 및 단축어

위젯마다 한 항목만 표시합니다. iOS에서는 위젯을 길게 눌러 편집하고 Android에서는 추가할 때 선택하세요. 여러 항목을 보려면 위젯을 더 추가하세요. 값을 누르면 상세 화면이, +를 누르면 입력 화면이 열립니다. Android에서는 아이콘을 길게 누르세요. iOS에서는 단축어에서 HealthMore을 검색해 로컬 기록을 저장하거나 조회하세요. iOS 빠른 기록에서 항목과 값을 지정하면 앱을 열지 않고 현재 시각으로 새 기록을 저장합니다. 단위를 생략하면 선호 단위를 사용합니다. 측정 시각을 지정하여 저장할 수도 있습니다.

위젯을 추가하면 다른 사람에게 선택한 항목 이름, 로컬 측정값과 시간이 보일 수 있습니다. 연결하고 허용한 시스템 건강 데이터는 기기 내 제한된 표시용 미리보기로 나타나며 로컬 기록에 저장되지 않습니다. 앱 잠금은 표시와 단축어 읽기 및 쓰기를 차단합니다. 다음 동작이 결과를 어떻게 사용하는지 확인하세요.
