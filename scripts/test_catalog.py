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
    'CBC': 'WBC RBC HGB PLT NEUT LYMPH MONO EOS BASO HCT MCV MCH MCHC RDW MPV',
    'Glucose': 'HbA1c INS',
    'Lipids': 'TC TG HDL-C LDL-C ApoA1 ApoB Lp(a)',
    'Liver': 'ALT AST GGT ALP TBIL DBIL IBIL ALB TP GLOB',
    'Kidney': 'UA Cr urea BUN eGFR CysC',
    'Urinalysis': 'PRO UGLU pH SG UACR',
    'Electrolytes': 'K Na Cl Ca Mg P',
    'Thyroid': 'TSH FT3 FT4 T3 T4',
    'Hormones': 'E2 T PRL FSH LH',
    'Nutrition': '25OHD B12 B9 FER Fe Zn',
    'Cardiovascular': 'Hcy CK CK-MB LDH BNP',
    'Inflammation': 'CRP ESR',
}
expected_supplemental = {key: group for group, ids in supplemental_groups.items() for key in ids.split()}
assert len(expected_supplemental) == 74
# Every supplemental metric has a specific explanation in all supported locales.
about_source = json.loads((root / 'shared/metrics/about.json').read_text())
about_locales = {'zh-Hans', 'zh-Hant', 'en', 'ja', 'ko', 'de'}
assert set(about_source) == set(expected_supplemental)
for row in rows:
    if row['id'] not in about_source:
        assert 'about' not in row
        continue
    info = row['about']
    assert info == about_source[row['id']] and set(info) == about_locales
    assert all(isinstance(text, str) and len(text.strip()) >= 15 and not any(x in text.casefold() for x in ('todo', 'tbd', 'placeholder', '待补充', '待補充')) for text in info.values())
for locale in about_locales:
    assert len({v[locale].strip() for v in about_source.values()}) == len(about_source), locale
assert 'mg/L' in about_source['PRO']['en'] and '24-hour' in about_source['PRO']['en']
assert 'U/L' in about_source['CK-MB']['en'] and 'mass' in about_source['CK-MB']['en']
assert 'RDW-CV' in about_source['RDW']['en'] and 'RDW-SD' in about_source['RDW']['en']
assert 'mg/dL' in about_source['BUN']['en'] and 'mmol/L' in about_source['urea']['en']
assert '1.73 m²' in about_source['eGFR']['en']
print('74 unique supplemental descriptions in each of six languages (444), no system/custom duplicates')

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
    ('HGB MCHC ApoA1 ApoB ALB TP GLOB', 'g/dL', 1, 10),
]
checked = set()
for ids, unit, raw, expected in cases:
    for key in ids.split():
        assert math.isclose(raw * by_id[key]['factors'][unit], expected)
        checked.add((key, unit))
assert checked == {(r['id'], u) for r in rows for u in r['factors'] if u != r['unit']}
print(len(rows), 'metrics,', len(checked), 'conversion rules passed')
