"""Validate the complete native language resource sets and placeholder contract."""
import json, re, subprocess, plistlib, xml.etree.ElementTree as ET
from pathlib import Path
root=Path(__file__).resolve().parents[1]
lang=('fr','es','it')
translations=json.loads((root/'shared/metrics/translations.json').read_text())
base=set.union(*(set(translations[l]) for l in ('de','ja','ko')))
tokens=lambda s:sorted(re.findall(r'\{[A-Za-z_]+\}|%\d+\$[sdif]|\\\([A-Za-z_]+\)|\$[A-Za-z_]+',s))
for l in lang:
 table=translations[l]
 assert base<=set(table),(l,base-set(table))
 assert len(table)>1000,(l,len(table))
 for k,v in table.items():
  assert v.strip() and tokens(k)==tokens(v),(l,k,v)
for target in ('HealthMore','HealthMoreWidget'):
 folder=root/'ios'/target
 for orig in (folder/'en.lproj').glob('*.strings'):
  def load(p):
   data=subprocess.check_output(['plutil','-convert','xml1','-o','-',str(p)])
   return plistlib.loads(data)
  keys=load(orig)
  for l in lang:
   native=load(folder/(l+'.lproj')/orig.name)
   assert set(native)==set(keys),(l,orig.name)
   for k in keys:assert tokens(keys[k])==tokens(native[k]),(l,k)
res=root/'android/app/src/main/res'
def xmlstrings(folder):
 return {e.get('name'):''.join(e.itertext()) for file in folder.glob('*.xml') for e in ET.parse(file).getroot() if e.tag=='string'}
default=xmlstrings(res/'values')|xmlstrings(res/'values-en')
for l in lang:
 native=xmlstrings(res/('values-'+l))
 assert set(default)==set(native),(l,set(default)-set(native))
 for k in default:
  assert tokens(default[k])==tokens(native[k]),(l,k)
print('PASS: FR/ES/IT 1000+ shared locale keys each; native iOS and Android resources/format tokens complete.')
