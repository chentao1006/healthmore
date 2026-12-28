"""Audit complete public HealthKit numeric mappings against the selected Xcode SDK."""
from pathlib import Path
import json, re, subprocess
root = Path(__file__).resolve().parents[1]
bridge = (root/'ios/HealthMore/Services/HealthBridge.swift').read_text()
mapping = re.findall(r'\.init\("([^"]+)", \.([A-Za-z][A-Za-z0-9]*)\s*,',bridge)
assert len(mapping) == len({identifier.lower() for _,identifier in mapping})
catalog = {row['id']:row for row in json.loads((root/'shared/metrics/v1.json').read_text())}
assert all(key in catalog for key,_ in mapping)
sdk = Path(subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-path'],text=True).strip())
header=(sdk/'System/Library/Frameworks/HealthKit.framework/Headers/HKTypeIdentifiers.h').read_text()
public = {identifier.lower() for identifier in re.findall(r'HK_EXTERN HKQuantityTypeIdentifier const HKQuantityTypeIdentifier(\w+)',header)}
mapped = {identifier.lower() for _,identifier in mapping}
assert public == mapped, (sorted(public-mapped), sorted(mapped-public))
# Dietary measurements never use a laboratory concentration's ID.
assert all(key.startswith('dietary') for key,identifier in mapping if identifier.startswith('dietary'))
assert dict(mapping)['GLU']=='bloodGlucose'
assert all(key in catalog for key in ['GLU','PPG','sleep','deep','REM','coreSleep','inBed','awakeSleep','mindfulness','standHours','workoutDuration','handwashingDuration','toothbrushingDuration'])
print(len(mapped),'public HealthKit quantity mappings audited;',len(catalog),'shared catalog metrics')
