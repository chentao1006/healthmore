from pathlib import Path
from website_content import L, DESKTOP, REMINDERS, PUBLIC_SUPPLEMENT_COUNT, SOURCE_SUPPLEMENT_COUNT
from distribution_links import readme_links, STORE_NAMES
from submission_health_policy import HEALTH_POLICY
import re
ROOT=Path(__file__).resolve().parent.parent
files={'zh-Hans':'README.md','zh-Hant':'README.zh-Hant.md','en':'README.en.md','ja':'README.ja.md','ko':'README.ko.md','de':'README.de.md'}
from additional_locale_content import ADDITIONAL
files.update({k:f'README.{k}.md' for k in ADDITIONAL})
brand='<img alt="HealthMore" src="docs/branding/icon-readme.png" width="96" height="96">'
nav=' · '.join(f'[{L[k]["label"]}]({v})' for k,v in files.items())
info={
'zh-Hant':['iOS / iPadOS 17+：在 Xcode 開啟 `ios/HealthMore.xcodeproj`，選擇 HealthMore 與 iPhone 或 iPad 模擬器。','Android 10+：在 Android Studio 開啟 `android/`，使用 JDK 17 / API 36。','量測資料保留原值和原單位；標準值為原值乘單位係數。只合併匯入，不覆蓋舊資料；無自動同步。','加密備份與交換規格','需求與界面驗收（中文）'],
'en':['iOS / iPadOS 17+: open `ios/HealthMore.xcodeproj` in Xcode, select HealthMore and an iPhone or iPad simulator.','Android 10+: open `android/` in Android Studio. JDK 17 and Android SDK 36 are required.','Measurements keep the original value and unit; the canonical value is the original value multiplied by the conversion factor. Imports merge without overwriting; automatic sync is not supported.','Encrypted backups and exchange format (Chinese documentation)','Requirements and UI verification (Chinese documentation)'],
'ja':['iOS / iPadOS 17 以降：Xcode で `ios/HealthMore.xcodeproj` を開き、HealthMore と iPhone または iPad シミュレーターを選択。','Android 10 以降：Android Studio で `android/` を開きます。JDK 17 と Android SDK 36 が必要。','測定値は元の値と単位を保持し、標準値は元の値に係数を掛けたものです。インポートは既存記録を上書きしません。自動同期は未対応。','暗号化バックアップと交換形式（中国語）','要件と UI 検証（中国語）'],
'ko':['iOS / iPadOS 17+: Xcode에서 `ios/HealthMore.xcodeproj`를 열어 HealthMore 및 iPhone 또는 iPad 시뮬레이터를 선택합니다.','Android 10+: Android Studio에서 `android/`를 엽니다. JDK 17과 Android SDK 36이 필요합니다.','원래 측정값과 단위를 유지하며 표준값은 원래 값에 변환 계수를 곱한 값입니다. 가져오기는 기존 기록을 덮어쓰지 않으며 자동 동기화는 지원하지 않습니다.','암호화 백업 및 교환 형식(중국어)','요구사항 및 UI 검증(중국어)'],
'de':['iOS / iPadOS 17+: `ios/HealthMore.xcodeproj` in Xcode öffnen, HealthMore und einen iPhone- oder iPad-Simulator auswählen.','Android 10+: `android/` in Android Studio öffnen; JDK 17 und Android SDK 36 werden benötigt.','Messungen behalten Originalwert und Einheit; der Standardwert entspricht dem Originalwert mal Umrechnungsfaktor. Import führt Daten zusammen, ohne bestehende Einträge zu überschreiben; keine automatische Synchronisierung.','Verschlüsselte Sicherung und Austauschformat (chinesische Dokumentation)','Anforderungen und UI-Prüfung (chinesische Dokumentation)']}
info.update({k:d["README_INFO"] for k,d in ADDITIONAL.items()})
catalog_note={
 'zh-Hans':f'目前公开下载的 1.0 版含 {PUBLIC_SUPPLEMENT_COUNT} 项补充指标。本仓库开发源码已扩展至 {SOURCE_SUPPLEMENT_COUNT} 项；扩展目录以实际新版发布为准。',
 'zh-Hant':f'目前公開下載的 1.0 版含 {PUBLIC_SUPPLEMENT_COUNT} 項補充指標。本儲存庫開發原始碼已擴充至 {SOURCE_SUPPLEMENT_COUNT} 項；擴充目錄以實際新版發布為準。',
 'en':f'The currently distributed version 1.0 contains {PUBLIC_SUPPLEMENT_COUNT} supplemental metrics. Development source in this repository expands the catalog to {SOURCE_SUPPLEMENT_COUNT}; the expanded catalog is not yet part of the public download.',
 'ja':f'現在公開されている 1.0 版には補足検査項目が {PUBLIC_SUPPLEMENT_COUNT} 種類あります。本リポジトリの開発版では {SOURCE_SUPPLEMENT_COUNT} 種類に拡張していますが、公開ダウンロード版にはまだ含まれません。',
 'ko':f'현재 공개 다운로드 버전 1.0에는 보충 지표 {PUBLIC_SUPPLEMENT_COUNT}개가 포함되어 있습니다. 이 저장소의 개발 소스에서는 {SOURCE_SUPPLEMENT_COUNT}개로 확장되었으며 공개 다운로드 버전에는 아직 포함되지 않습니다.',
 'de':f'Die derzeit bereitgestellte Version 1.0 enthält {PUBLIC_SUPPLEMENT_COUNT} ergänzende Messwerte. Der Entwicklungsstand dieses Repositorys erweitert den Katalog auf {SOURCE_SUPPLEMENT_COUNT}; die Erweiterung ist noch nicht Teil des öffentlichen Downloads.',
}
catalog_note.update({
 "fr": f"La version 1.0 distribuée contient {PUBLIC_SUPPLEMENT_COUNT} indicateurs complémentaires ; le code de développement en contient {SOURCE_SUPPLEMENT_COUNT}.",
 "es": f"La versión 1.0 distribuida contiene {PUBLIC_SUPPLEMENT_COUNT} indicadores complementarios; el código de desarrollo contiene {SOURCE_SUPPLEMENT_COUNT}.",
 "it": f"La versione 1.0 distribuita contiene {PUBLIC_SUPPLEMENT_COUNT} indicatori integrativi; il codice di sviluppo ne contiene {SOURCE_SUPPLEMENT_COUNT}.",
})
if SOURCE_SUPPLEMENT_COUNT == PUBLIC_SUPPLEMENT_COUNT:
 catalog_note={k:'' for k in files}
for k,v in files.items():
 if k=='zh-Hans':continue
 d=L[k]; x=info[k]; title=STORE_NAMES.get(k,"HealthMore"); catalog_intro=catalog_note[k]+'\n\n' if catalog_note[k] else ''; s=f'{brand}\n\n# {title}\n\n{nav}\n\n{readme_links(k)}\n**{d["readme"]}**\n\n{d["distribution_privacy"]}\n\n{d["distribution_help"]}\n\n{HEALTH_POLICY[k]["guide"]}\n\n{d["headline"]} {d["intro"]}\n\n## {d["feature_title"]}\n\n'+''.join(f'- **{a}** — {b}\n' for a,b in d['features'])+f'\n{d["notice"]}\n\n## {REMINDERS[k][0]}\n\n{REMINDERS[k][2]}\n\n## {d["dev"]}\n\n{catalog_intro}- {x[0]}\n- {x[1]}\n\n```sh\ncd android\n./gradlew assembleDebug\n```\n\n## {d["test"]}\n\n{x[2]}\n\n```sh\nswift scripts/generate.swift\npython3 scripts/test_catalog.py\npython3 scripts/test_localizations.py\npython3 scripts/build_healthmore_site.py\npython3 scripts/test_website.py\n```\n\n- [{x[3]}](docs/transfer.md)\n- [{x[4]}](docs/ui-review.md) · [docs/requirements.md](docs/requirements.md)\n- [Website]({k}/index.html) · [{d["nav"][1]}]({k}/guide/index.html) · [{d["nav"][2]}]({k}/privacy/index.html) · [{d["nav"][3]}]({k}/support/index.html)\n'
 title,usage,privacy=DESKTOP[k]
 s+=f"\n## {title}\n\n{usage}\n\n{privacy}\n"
 (ROOT/v).write_text(s,encoding='utf-8')
p=ROOT/'README.md'; s=p.read_text(); s=re.sub(r'^\[简体中文\]\(README\.md\)[^\n]*$',lambda _:nav,s,count=1,flags=re.M); p.write_text(s,encoding='utf-8'); lines=s.splitlines();
if '[English](README.en.md)' not in s:
 lines.insert(1,'\n'+nav+'\n');s='\n'.join(lines)+'\n\n## 官网与声明\n\n[官网预览](zh-Hans/index.html) · [使用指南](zh-Hans/guide/index.html) · [隐私声明](zh-Hans/privacy/index.html) · [帮助与支持](zh-Hans/support/index.html)。官网地址：[healthmore.ct106.com](https://healthmore.ct106.com/)。应用尚未在商店发布。\n\n```sh\npython3 scripts/build_healthmore_site.py\npython3 scripts/test_website.py\npython3 -m http.server 8000 --bind 127.0.0.1\n```\n';p.write_text(s,encoding='utf-8')

s=p.read_text()
if not s.startswith(brand):
 s=re.sub(r'^<picture><source media="\(prefers-color-scheme: dark\)" srcset="docs/branding/icon-dark.png"><img alt="HealthMore" src="docs/branding/icon-light.png" width="96" height="96"></picture>\s*', '', s, count=1)
 p.write_text(brand+'\n\n'+s,encoding='utf-8')

# Preserve the hand-maintained Simplified Chinese README outside the marked block.
s=p.read_text()
block=readme_links('zh-Hans').replace('<!-- distribution-links:end -->', '\n'+L['zh-Hans']['distribution_privacy']+'\n\n'+L['zh-Hans']['distribution_help']+'\n\n'+HEALTH_POLICY['zh-Hans']['guide']+'\n<!-- distribution-links:end -->')
if '<!-- distribution-links:start -->' in s:
 s=re.sub(r'<!-- distribution-links:start -->.*?<!-- distribution-links:end -->\n?',lambda _:block,s,flags=re.S)
else:
 assert nav in s
 s=s.replace(nav,nav+'\n\n'+block,1)
s=re.sub(r'^# (?:衡记|健康益|健康\+)(?:：[^\n]*| - [^\n]*| HealthMore)?$', '# '+STORE_NAMES['zh-Hans'],s,count=1,flags=re.M)
s=s.replace('当前版本完全离线，不发起网络请求，不收集使用统计，也不向服务器发送健康记录或设备标识。','应用的健康记录功能可完全离线使用，不收集使用统计，也不向服务器发送健康记录或设备标识。')
# Reminder section is shared with the localized site and remains idempotent.
reminder_title,_,reminder_details=REMINDERS['zh-Hans']
reminder_block='<!-- record-reminders:start -->\n## '+reminder_title+'\n\n'+reminder_details+'\n<!-- record-reminders:end -->\n\n'
if '<!-- record-reminders:start -->' in s:
 s=re.sub(r'<!-- record-reminders:start -->.*?<!-- record-reminders:end -->\n*',lambda _:reminder_block,s,flags=re.S)
else:
 assert '## 本地开发' in s
 s=s.replace('## 本地开发',reminder_block+'## 本地开发',1)
catalog_block=('<!-- catalog-release:start -->\n'+catalog_note['zh-Hans']+'\n<!-- catalog-release:end -->\n\n') if catalog_note['zh-Hans'] else ''
if '<!-- catalog-release:start -->' in s:
 s=re.sub(r'<!-- catalog-release:start -->.*?<!-- catalog-release:end -->\n*',lambda _:catalog_block,s,flags=re.S)
elif catalog_block:
 s=s.replace('## 本地开发\n\n','## 本地开发\n\n'+catalog_block,1)
p.write_text(s,encoding='utf-8')
