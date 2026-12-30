#!/usr/bin/env python3
"""Copy verified native screenshot-test outputs into the multilingual website source assets."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import struct

ROOT=Path(__file__).resolve().parent.parent
LOCALES=('zh-Hans','zh-Hant','en','ja','ko','de','fr','es','it')
SLOTS={'ios':('08-summary','11-detail'),'android':('13-browse','34-backup')}


def dimensions(path):
    data=path.read_bytes()
    if data[:8] != b'\x89PNG\r\n\x1a\n':
        raise ValueError(f'Not a native PNG screenshot: {path}')
    width,height=struct.unpack('>II',data[16:24])
    if width<800 or height<1600 or height<width:
        raise ValueError(f'Unexpected screenshot resolution {width}×{height}: {path}')
    return hashlib.sha256(data).hexdigest()


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--ios',type=Path,required=True,help='xcresulttool export attachments output directory')
    parser.add_argument('--ios-summary',type=Path,help='optional newer summary-only captures from the native Debug simulator fixture')
    parser.add_argument('--android',type=Path,required=True,help='directory with captured website-<locale>-android-*.png files')
    args=parser.parse_args()
    manifest=json.loads((args.ios/'manifest.json').read_text())
    attachments=[a for test in manifest if 'testWebsiteLocalizedExamples' in test['testIdentifier'] for a in test['attachments'] if not a['isAssociatedWithFailure']]
    sources={}
    for locale in LOCALES:
        for plat,slots in SLOTS.items():
            for name in slots:
                prefix=f'website-{locale}-{plat}-{name}'
                if plat=='ios' and name=='08-summary' and args.ios_summary:
                    path=args.ios_summary/(prefix+'.png')
                elif plat=='ios':
                    matches=[a for a in attachments if a['suggestedHumanReadableName'].startswith(prefix+'_')]
                    if len(matches)!=1: raise ValueError(f'Expected one successful screenshot attachment named {prefix}, found {len(matches)}')
                    path=args.ios/matches[0]['exportedFileName']
                else:
                    path=args.android/(prefix+'.png')
                sources[(locale,plat,name)]=(path,dimensions(path))
    for plat,slots in SLOTS.items():
        for name in slots:
            if len({sources[(locale,plat,name)][1] for locale in LOCALES}) != len(LOCALES):
                raise ValueError(f'Duplicate screenshots across languages: {plat} {name}')
    # Validate all 24 before writing any existing website asset.
    for (locale,plat,name),(path,_) in sources.items():
        target=ROOT/'docs'/'website-screenshots'/locale/plat/(name+'.png')
        target.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(path,target)
    print(f'Imported {len(sources)} unique native screenshots across {len(LOCALES)} languages')

if __name__=='__main__':
    main()
