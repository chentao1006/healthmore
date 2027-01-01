"""Verified distribution destinations shared by website and all README languages."""
from html import escape
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parent.parent
APPLE = "https://apps.apple.com/app/id6853467463"
PLAY = "https://play.google.com/store/apps/details?id=com.ct106.healthmore"
APK = "https://healthmore.ct106.com/download/healthmore.apk"
# Store URLs are assigned but not publicly available until the stores approve.
# Localized product display titles for this source checkout; changing these does not update store listing metadata.
STORE_NAMES = {"zh-Hans": "衡记 - 补全健康记录", "zh-Hant": "衡記 - 補全健康記錄"}
STORE_STATUS = {
    "zh-Hans": ("免费下载", "App Store 审核中 · Google Play 尚未发布", "下载 Android APK"),
    "zh-Hant": ("免費下載", "App Store 審核中 · Google Play 尚未發布", "下載 Android APK"),
    "en": ("Free download", "App Store under review · Google Play not yet available", "Download Android APK"),
    "ja": ("無料ダウンロード", "App Store 審査中 · Google Play 未公開", "Android APK をダウンロード"),
    "ko": ("무료 다운로드", "App Store 심사 중 · Google Play 출시 전", "Android APK 다운로드"),
    "de": ("Kostenloser Download", "App Store in Prüfung · Google Play noch nicht verfügbar", "Android-APK herunterladen"),
}

from additional_locale_content import ADDITIONAL
STORE_NAMES.update({"en":"HealthMore - More Health Data","ja":"HealthMore - 健康記録をもっと","ko":"HealthMore - 건강 기록 더하기","de":"HealthMore - Gesundheitswerte"})
STORE_NAMES.update({language: data["STORE_TITLE"] for language, data in ADDITIONAL.items()})
STORE_STATUS.update({language: data["STORE_STATUS"] for language, data in ADDITIONAL.items()})

def direct_release():
    """Publish only when the actual release APK and well-formed metadata are present."""
    binary = ROOT / "download/healthmore.apk"
    manifest = ROOT / "download/update_android.json"
    if not binary.exists() and not manifest.exists():
        return None
    assert binary.is_file() and binary.stat().st_size > 100, "Missing release APK"
    data = json.loads(manifest.read_text())
    assert type(data["versionCode"]) is int and data["versionCode"] > 0
    assert isinstance(data["versionName"], str) and data["versionName"]
    assert data["downloadUrl"] == APK
    assert isinstance(data["releaseNotes"], str)
    return data

def store_badges(prefix, locale):
    # Official Apple and Google artwork, matching the site's locale.
    # Apple widths follow the official SVG viewBox; Google PNGs retain all artwork.
    localized = {
        "zh-Hans": ("zh-cn", 109, "从 App Store 下载", "去 Google Play 商店下载"),
        "zh-Hant": ("zh-tw", 109, "從 App Store 下載", "Google Play 立即下載"),
        "de": ("de", 120, "Im App Store laden", "Jetzt bei Google Play"),
        "fr": ("fr", 127, "Télécharger dans l’App Store", "Disponible sur Google Play"),
        "es": ("es", 120, "Descargar en el App Store", "Disponible en Google Play"),
        "it": ("it", 120, "Scarica su App Store", "Disponibile su Google Play"),
        "ja": ("ja", 109, "App Store からダウンロード", "Google Play で手に入れよう"),
        "ko": ("ko", 130, "App Store에서 다운로드", "Google Play에서 다운로드"),
    }
    if locale in localized:
        code, apple_width, apple_alt, play_alt = localized[locale]
        apple_asset, play_asset = f"app-store-{code}.svg", f"google-play-{code}.png"
    else:
        apple_asset, play_asset, apple_width = "app-store.png", "google-play.png", 135
        apple_alt, play_alt = "Download on the App Store", "Get it on Google Play"
    return (f'<a href="{APPLE}"><img src="{prefix}assets/badges/{apple_asset}" alt="{apple_alt}" width="{apple_width}" height="40"></a> '
            f'<a href="{PLAY}"><img src="{prefix}assets/badges/{play_asset}" alt="{play_alt}" width="135" height="40"></a>')

def website_links(locale, prefix, intro=None):
    title, _, label = STORE_STATUS[locale]
    release = direct_release()
    download = (f'<a class="apk-download" href="{prefix}download/healthmore.apk?v={release["versionCode"]}" download>'
                f'<svg aria-hidden="true" viewBox="0 0 24 24" width="19" height="19" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3v12m-5-5 5 5 5-5M4 16v4h16v-4"/></svg>{escape(label)}</a>') if release else ""
    heading = (f'<h2 class="download-title">{escape(title)}</h2><p class="blog-download-copy">{escape(intro)}</p>' if intro is not None else f'<p class="download-title">{escape(title)}</p>')
    return (f'<div class="distribution">{heading}<div class="download-buttons">'
            f'{store_badges(prefix, locale)}{download}</div></div>')

def readme_links(locale):
    title, status, label = STORE_STATUS[locale]
    release = direct_release()
    download = f' <a href="{APK}?v={release["versionCode"]}"><img src="assets/badges/android-apk.svg" alt="{escape(label)}" width="135" height="40"></a>' if release else ""
    return f'<!-- distribution-links:start -->\n**{title}**\n\n{store_badges("", locale)}{download}\n\n{status}\n<!-- distribution-links:end -->\n'
