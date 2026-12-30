#!/bin/bash
# Capture only summary screens from the real Debug iOS app, with in-memory synthetic fixtures.
# Use a booted disposable simulator UDID, a Debug-iphonesimulator HealthMore.app, and output folder.
set -euo pipefail
if [[ $# != 3 ]]; then echo "Usage: $0 <simulator-udid> <Debug-iphonesimulator/HealthMore.app> <output-dir>"; exit 2; fi
sim=$1 app=$2 output=$3
[[ "$app" == */Debug-iphonesimulator/HealthMore.app ]] || { echo 'Refusing non-simulator or non-Debug app'; exit 2; }
xcrun simctl list devices booted -j | python3 -c 'import json,sys; d=[x for v in json.load(sys.stdin)["devices"].values() for x in v if x["udid"]==sys.argv[1] and x["state"]=="Booted" and "iPhone" in x["name"]]; assert len(d)==1, "A booted disposable iPhone simulator is required"' "$sim"
mkdir -p "$output"
xcrun simctl install "$sim" "$app"
locales=(zh-Hans zh-Hant en ja ko de fr es it)
regions=(zh_CN zh_TW en_US ja_JP ko_KR de_DE fr_FR es_ES it_IT)
for i in "${!locales[@]}"; do
  lang=${locales[$i]} region=${regions[$i]}
  xcrun simctl terminate "$sim" com.ct106.healthmore >/dev/null 2>&1 || true
  xcrun simctl launch "$sim" com.ct106.healthmore -uiTest -labFixtures -annualLabFixtures -AppleLanguages "($lang)" -AppleLocale "$region"
  dest="$output/website-$lang-ios-08-summary.png"
  # A cold simulator may briefly show a nearly blank launch screen. Wait and
  # retry until meaningful-size image data exists; still inspect every native capture.
  for attempt in 1 2 3 4; do
    sleep 4
    xcrun simctl io "$sim" screenshot "$dest"
    if [[ $(wc -c < "$dest") -ge 100000 ]]; then break; fi
  done
  [[ $(wc -c < "$dest") -ge 100000 ]] || { echo "Summary did not finish rendering: $lang"; exit 1; }
done
xcrun simctl terminate "$sim" com.ct106.healthmore >/dev/null 2>&1 || true
