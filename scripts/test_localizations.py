"""Ensure the shared additional-languages dictionary covers every UI and catalog key."""
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
translations = json.loads((root / "shared/metrics/translations.json").read_text())
metrics = json.loads((root / "shared/metrics/v1.json").read_text())
assert set(translations) == {"ja", "ko", "de", "fr", "es", "it"}
keys = {row[field][2] for row in metrics for field in ("name", "group")}
pattern = r'\b(?:tr|t)\s*\(\s*"([^"\\]*(?:\\.[^"\\]*)*)"\s*,\s*"([^"\\]*(?:\\.[^"\\]*)*)"\s*,\s*"([^"\\]*(?:\\.[^"\\]*)*)"'
for source in [*(root / "ios/HealthMore").rglob("*.swift"), *(root / "android/app/src/main").rglob("*.kt")]:
    keys.update(c for _, _, c in re.findall(pattern, source.read_text(), re.S))
for lang, table in translations.items():
    missing = keys - table.keys()
    assert not missing, (lang, sorted(missing))
    for key in keys:
        value = table[key]
        assert value.strip(), (lang, key)
        assert re.findall(r"\{[nm]\}", value) == re.findall(r"\{[nm]\}", key), (lang, key)
print(f"{len(keys)} UI/metric/category keys covered in each of {len(translations)} additional locales")
