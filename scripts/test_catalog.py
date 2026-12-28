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
