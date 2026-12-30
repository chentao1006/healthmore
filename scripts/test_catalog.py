import json
import math
from pathlib import Path

root = Path(__file__).resolve().parents[1]
rows = json.loads((root / 'shared/metrics/v1.json').read_text())
by_id = {r['id']: r for r in rows}
assert len(rows) == len(by_id) >= 100
for row in rows:
    assert len(row['name']) == len(row['group']) == 3
    assert all(row['name']) and all(row['group'])
    assert row['factors'][row['unit']] == 1
    for factor in row['factors'].values():
        assert factor > 0 and math.isfinite(factor)
        assert math.isclose(1.2345 * factor / factor, 1.2345)
assert by_id['Lp(a)']['factors'] == {'mg/dL': 1}
# Product taxonomy must not depend on which system provider happens to be installed.
# Legacy fasting/postprandial IDs remain exchange-compatible but don't duplicate
# the unified glucose presentation; preserve full native and local history.
supplemental_groups = {
    'CBC': 'WBC RBC HGB PLT NEUT LYMPH MONO EOS BASO HCT MCV MCH MCHC RDW MPV NEUT-PCT LYMPH-PCT MONO-PCT EOS-PCT BASO-PCT RET-PCT RET-ABS RDW-SD',
    'Glucose': 'HbA1c INS CPEP',
    'Lipids': 'TC TG HDL-C LDL-C ApoA1 ApoB Lp(a)',
    'Liver': 'ALT AST GGT ALP TBIL DBIL IBIL ALB TP GLOB',
    'Kidney': 'UA Cr urea BUN eGFR CysC',
    'Urinalysis': 'PRO UGLU pH SG UACR',
    'Electrolytes': 'K Na Cl Ca Mg P TCO2',
    'Thyroid': 'TSH FT3 FT4 T3 T4 TPOAb TgAb',
    'Hormones': 'E2 T PRL FSH LH P4',
    'Nutrition': '25OHD B12 B9 FER Fe Zn TRF TIBC TSAT',
    'Cardiovascular': 'Hcy CK CK-MB LDH BNP NT-proBNP',
    'Inflammation': 'CRP ESR',
    'Coagulation': 'PT INR aPTT TT FIB-Clauss D-Dimer-FEU D-Dimer-DDU',
    'Pancreas': 'AMY LIP',
}
expected_supplemental = {key: group for group, ids in supplemental_groups.items() for key in ids.split()}
assert len(expected_supplemental) == 100
# Every built-in metric has a specific explanation in all supported locales.
about_source = json.loads((root / 'shared/metrics/about.json').read_text())
about_locales = {'zh-Hans', 'zh-Hant', 'en', 'ja', 'ko', 'de', 'fr', 'es', 'it'}
assert set(about_source) == set(by_id) and set(expected_supplemental) <= set(about_source)
for row in rows:
    info = row['about']
    assert info == about_source[row['id']] and set(info) == about_locales
    assert all(isinstance(text, str) and len(text.strip()) >= (15 if row["supplemental"] else 5) and 'TODO' not in text and not any(x in text.casefold() for x in ('tbd', 'placeholder', '待补充', '待補充')) for text in info.values())
for locale in about_locales:
    assert len({v[locale].strip() for v in about_source.values()}) == len(about_source), locale
assert 'mg/L' in about_source['PRO']['en'] and '24-hour' in about_source['PRO']['en']
assert 'U/L' in about_source['CK-MB']['en'] and 'mass' in about_source['CK-MB']['en']
assert 'RDW-CV' in about_source['RDW']['en'] and 'RDW-SD' in about_source['RDW']['en']
assert 'mg/dL' in about_source['BUN']['en'] and 'mmol/L' in about_source['urea']['en']
assert '1.73 m²' in about_source['eGFR']['en']
print(f"{len(about_source)} localized built-in metric descriptions × nine languages; {len(expected_supplemental)} supplements unchanged")

assert all(type(row.get('supplemental')) is bool and row.get('groupKey') for row in rows)
assert {r['id']: r['groupKey'] for r in rows if r['supplemental']} == expected_supplemental
assert all(not by_id[k]['supplemental'] and by_id[k]['unit'] == 'mmol/L' for k in ('GLU','FPG','PPG'))
assert by_id['urea']['unit'] == 'mmol/L' and by_id['BUN']['unit'] == 'mg/dL'
assert by_id['CK-MB']['unit'] == 'U/L' and by_id['PRO']['unit'] == 'mg/L'
assert by_id['dietaryFolate']['groupKey'] != by_id['B9']['groupKey']
assert all(by_id[k]['unit'] == '10⁹/L' for k in ('NEUT','LYMPH','MONO','EOS','BASO'))

cases = [
    ('weight lean', 'lb', 1, .45359237),
    ('height waist hip', 'in', 1, 2.54),
    ('height waist hip', 'ft', 1, 30.48),
    ('height waist hip', 'm', 1, 100),
    ('UA', 'mg/dL', 1, 59.48),
    ('FPG PPG GLU', 'mg/dL', 18.018, 1),
    ('TC LDL-C HDL-C', 'mg/dL', 38.67, 1),
    ('TG', 'mg/dL', 88.57, 1),
    ('HGB MCHC ApoA1 ApoB ALB TP GLOB FIB-Clauss TRF', 'g/dL', 1, 10),
    ('FIB-Clauss TRF', 'mg/dL', 100, 1),
    ('TIBC', 'μg/dL', 55.845, 10),
    ('D-Dimer-FEU', 'μg/L(FEU)', 1, 1),
    ('D-Dimer-DDU', 'μg/L(DDU)', 1, 1),
    ('D-Dimer-FEU', 'mg/L(FEU)', 1, 1000),
    ('D-Dimer-DDU', 'mg/L(DDU)', 1, 1000),
    ('D-Dimer-FEU', 'μg/mL(FEU)', 1, 1000),
    ('D-Dimer-DDU', 'μg/mL(DDU)', 1, 1000),
]
checked = set()
for ids, unit, raw, expected in cases:
    for key in ids.split():
        assert math.isclose(raw * by_id[key]['factors'][unit], expected)
        checked.add((key, unit))
assert checked == {(r['id'], u) for r in rows for u in r['factors'] if u != r['unit']}
print(len(rows), 'metrics,', len(checked), 'conversion rules passed')

# Clinical additions require distinct specimen/assay semantics and source evidence.
clinical_sources = json.loads((root / 'shared/metrics/clinical-sources.json').read_text())
assert len(clinical_sources) == 26
for key, entry in clinical_sources.items():
    assert key in expected_supplemental and by_id[key]['groupKey'] == entry['category']
    assert by_id[key]['unit'] == entry['canonical_unit']
    assert by_id[key]['aggregation'] == 'mean'
    assert entry['specimen'] and entry['references']
    assert all(ref.startswith(('https://medlineplus.gov/', 'https://www.mayocliniclabs.com/', 'https://loinc.org/')) for ref in entry['references'])
for key, suffix, invalid in [('D-Dimer-FEU', 'FEU', 'DDU'), ('D-Dimer-DDU', 'DDU', 'FEU')]:
    assert all(suffix in u and invalid not in u for u in by_id[key]['factors'])
assert set(by_id['TPOAb']['factors']) == set(by_id['TgAb']['factors']) == {'IU/mL'}
assert by_id['INR']['unit'] == '' and by_id['PT']['unit'] == by_id['aPTT']['unit'] == 's'
assert by_id['RDW']['unit'] == '%' and by_id['RDW-SD']['unit'] == 'fL'
assert by_id['RET-ABS']['unit'] == '10⁹/L' and by_id['RET-PCT']['unit'] == '%'
assert all(by_id[k+'-PCT']['unit'] == '%' and by_id[k]['unit'] == '10⁹/L' for k in ('NEUT','LYMPH','MONO','EOS','BASO'))
print('26 evidence-backed definitions, assay-specific units and independent measurements verified')
