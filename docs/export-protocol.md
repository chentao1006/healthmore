# HealthMore report export protocol v1

Ordinary report export is separate from the existing import/backup Archive v1 and encrypted HSET1 container. Ordinary JSON/CSV report files are not silently interpreted as backups. The complete backup must remain capable of reading previously generated .healthmore and .healthset files and preserve all original local IDs, notes, optional paired values and meal context. System health authorization, device credentials, private keys and system records are never archived in a complete local backup.

## Snapshot and privacy

All renderers use one immutable snapshot of the requested range, selected metric definitions and eligible records. The default data source is local only; system records are optional and must be explicitly selected with a clear privacy notice. If system health is off, not connected, unavailable, or the requested range is not fully covered, do not silently treat an empty/partial read as full historical coverage. Do not query platform health types not already part of app scope. No network, AI call, or automatic uploads. Notes and personal information are not included unless explicitly requested. The existing model stores no identity information, batch/attachment relations or reference ranges; these options must be omitted or documented as unavailable, never fabricated. The local model does not distinguish manual versus imported records: use source.type local rather than claiming provenance. The existing timestamp stores an absolute instant, not originating timezone. Report timezone is chosen for date bounds/display; measurement timezone is null if unknown.

Range rules: date selections are report-timezone calendar dates; include end day by exclusive next local midnight. All timestamps are canonical ISO 8601 UTC (fractional seconds allowed). Freeze upper bound when extraction begins, sort consistently by measured_at then id, never deduplicate only by date/value. Canonical display metric IDs use existing FPG/PPG→GLU rules while original ID is available when changed; preserve explicit or legacy meal context. Paired BP values remain one record with secondary_value. Group by stable shared groupKey, not display translations. Never sum provider daily totals together with local manual records. Derived summaries may prefer provider totals and exclude overlapping local values, or calculate separate source-specific series; raw exports preserve distinct records with source and aggregation clearly labeled. Do not treat partial coverage as zero. For low frequency labs, glucose and BP, keep original records; use only supported statistics. Values missing or unavailable remain absent/null/empty, never 0.

## JSON

The top-level structure below is the report protocol. Format and schema_version distinguish these reports from backup and legacy exchange files. Fields not supported by source are omitted or null (optional only). Keep report metadata explicit, including source selection, count/coverage and time range if available. Machine field names and IDs are language-independent. All numeric values are JSON numbers, finite; use shared metric conversion definitions.

- format: healthmore.export
- schema_version: 1
- exported_at: UTC ISO 8601
- locale: BCP 47
- timezone: report IANA timezone
- metrics: id, localized name, stable category, canonical_unit, value_type (decimal for current model), fields (component ID array when paired)
- measurements: id, metric_id, measured_at, timezone (original if known, null otherwise), value (original measurement), unit, normalized_value, normalized_unit, secondary_value and secondary_normalized_value (optional paired), original_metric_id if different, condition.meal_context when known, source.type (local, apple_health, health_connect), aggregation (raw, daily_total); optional note only if explicitly selected.

For system cumulative daily totals, preserve provider-derived IDs and date boundaries. Do not disguise daily totals as raw samples. Machine-readable report fields are in original and canonical units regardless of visual unit presentation; a separate display unit/value may be included. Use the actual existing ID spelling and conversion factors.

## CSV long

Default English header:

    record_id,metric_id,metric_name,category,measured_at,timezone,value_type,value,unit,normalized_value,normalized_unit,secondary_value,secondary_normalized_value,condition,source,aggregation,note

Note column should be omitted by default (or left blank to preserve machine contract). condition carries meal_context token when set. UTF-8 BOM, RFC 4180 escaping, no thousands grouping and decimal point dot. Escape leading formula-trigger characters in user-supplied text fields without modifying legitimate negative numeric cells. Original values and paired secondary are numeric cells; undefined values empty. Local date aggregation and alignment in wide CSV must distinguish real records from arbitrary daily groups, and clearly identify policy. Wide exports must not silently discard incompatible units or paired data.

## Cross-platform verification

The file shared/export/fixture.json is an explicitly synthetic report fixture demonstrating field semantics (not a patient's records); shared/export/schema.json defines the versioned JSON format. Both renderers should be checked against the same semantic scenarios and generated files, not just validated by extension. Do not use synthetic data in real user exports. Record exact test limitations.

## Report presets and validation

The optional HSET1 `settings.reportPresets` array contains `{name, config}` entries. Configurations store format, range, scope, selected stable metric IDs, calendar bounds, source/notes preferences, locale, units, template and optional presentation flags. They do not store report payloads or expand OS permissions. Restore only when the user restores preferences, merge by name without replacing existing presets, and require an explicit system-data choice when generating a report. `paper` and `wideInterval` are optional; default A4 and exact time. Platform-specific dynamic scope choices may require re-selection after migration.

Native fixture tests generate six actual file formats from synthetic data. Android and iOS JSON and CSV agree on six individual local records, normalized units, contextual glucose and paired blood pressure; the iOS fixture additionally includes one provider daily total. Both produce parseable OOXML XLSX files, actual searchable PDF pages (A4/Letter), and valid PNGs. Both native implementations decrypt and read the other platform's real HSET1 preset fixture. Restore is merge-only; no whole-database replacement or invented batch, attachment or reference range support is claimed.

### iOS simulator UI regression

`HealthMoreUITests/Flows/testReportAllFormatsEndToEnd` uses a separate in-memory 27-record fixture and a per-run `ReportExportsUITest` directory. It taps each of the six format rows, generates the file, checks the preview and history, and verifies actual workbook cell content and switching sheets. `testReportEmptyDisablesGeneration` verifies the no-data case. `testReportScopedPreset` generates a today's single-metric report with an explicit synthetic note, saves the settings as a preset, reopens it and generates again. Output files can then be checked by `scripts/test_report_exports.py`; tests must not access the production report directory or real user HealthKit data.

Excel preview reads actual stored-ZIP OOXML entries created by this exporter, not a live health query or placeholder. The preview is limited to 100 rows and 40 columns per sheet; the full workbook remains unchanged for export and sharing. The native Quick Look preview previously rendered blank on iPhone Duo; the local preview now asserts a real header and metric ID and switches to the Measurements sheet in the UI test.

### Large-report safeguards

Human trend charts aggregate dense series into calendar intervals, bounded to at most 60 points per series, preserving true count and min/max where appropriate, separating source/aggregation/meal context, and not bridging missing bins. Annual reports use monthly bins. Machine-readable records remain complete; no raw-record sampling or silent truncation. Large raw JSON/CSV/XLSX use incremental file writers, with explicit Excel/ZIP limits; preview is bounded independently of file size. On 2026-12-29 both native implementations generated complete 216,777-row synthetic JSON/CSV/XLSX files, and `scripts/test_large_report_artifacts.py` independently verified all IDs, exact CSV values/units, raw sheet row count and ZIP CRC. iOS simulator JSON 0.81 s, CSV 1.30 s, XLSX 37.48 s (stored ZIP, 243 MiB); Android simulator capped 192 MiB Java heap JSON 2.99 s, CSV 3.77 s, compressed XLSX 17.96 s (20.9 MB). These timings measure synthetic file generation, not real HealthKit/Health Connect extraction or all device capabilities.

Markdown writes every selected record, including dense annual ranges and old Android presets carrying a compact summary flag; iOS Markdown and the ordinary PDF table no longer have any implicit row-count cutoff. Markdown is written incrementally and the iOS PDF is written directly to a protected temporary file. Only an explicitly selected PDF summary presentation may omit individual detail rows; it is labeled in the report. PNG is explicitly a visual overview with optional trend charts, rather than a raw-record table. To obtain each individual observation, choose the ordinary PDF, Markdown, CSV, JSON or XLSX. Chart aggregation does not change the raw dataset.

PNG automatically paginates using actual measured content and a safe raster dimension/pixel-memory budget; there is no fixed metric-count cap. Both vertical and square layouts retain every populated metric exactly once in ordered, numbered images. A single page is exported as one PNG; multi-page reports are previewed page by page and shared/saved as a complete set. Report history treats the set as one entry. Each image remains independently readable, with no clipping or silent omission. Empty input, provider read failure, storage/writing and spreadsheet format limits have distinct errors rather than an undifferentiated failure.

Report export defaults to the current app language; an explicit document language overrides it without changing the app language. Restoring the default preserves the app-language behavior. Backup, restore and legacy data exchange are accessible via Settings instead of being embedded in the Report Export tab.
