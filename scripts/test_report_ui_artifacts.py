#!/usr/bin/env python3
"""Validate actual files produced by the iOS report UI tests, never user records.

Pass the per-run ReportExportsUITest directories logged as REPORT_UI_RUN,
REPORT_SCOPE_RUN and REPORT_CONSENT_RUN. All are synthetic DEBUG fixtures.
"""
import argparse
import collections
import csv
import pathlib
import subprocess
import xml.etree.ElementTree as ET
import zipfile
from test_report_exports import check_json, check_csv, check_xlsx, check_png, compare


def files(folder, ext, count):
    paths = sorted(pathlib.Path(folder).glob('*.{}'.format(ext)))
    assert len(paths) == count, (folder, ext, len(paths), count)
    return paths


def full(folder):
    paths = {ext: files(folder, ext, 1)[0] for ext in ['pdf','md','csv','xlsx','json','png']}
    data = check_json(paths['json'])
    records = data['measurements']
    assert len(records) == 27
    assert collections.Counter(r['metric_id'] for r in records) == {'UA':9,'ALT':9,'Cr':9}
    assert all(r['source']['type'] == 'local' and not r.get('note') for r in records)
    assert not data['system_data_included'] and not data['notes_included']
    check_csv(paths['csv'], data=data)
    check_xlsx(paths['xlsx'])
    check_png(paths['png'])
    ns = {'m':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
    with zipfile.ZipFile(paths['xlsx']) as workbook:
        r = ET.fromstring(workbook.read('xl/worksheets/sheet2.xml')).findall('.//m:row', ns)
        actual = [[''.join(c.itertext()) for c in row.findall('m:c',ns)] for row in r]
        assert len(actual) == len(records)+1
        assert {row[0] for row in actual[1:]} == {item['id'] for item in records}
    markdown = paths['md'].read_text(encoding='utf-8')
    assert sum(line.startswith('| ') and '| Local records |' in line for line in markdown.splitlines()) == 27
    # The generated PDF must have real searchable text on each page.
    swift = '''import Foundation; import PDFKit
    let url=URL(fileURLWithPath:CommandLine.arguments[1]);
    guard let doc=PDFDocument(url:url),doc.pageCount>0 else{fatalError("unreadable PDF")};
    var body=""; for i in 0..<doc.pageCount { guard let page=doc.page(at:i),let text=page.string,!text.isEmpty else{fatalError("blank page")};body+=text+"\\n" };print(body)
    '''
    body = subprocess.check_output(['swift','-e',swift,str(paths['pdf'])],text=True)
    assert 'Records: 27' in body and all(name in body for name in ('Uric acid','Alanine aminotransferase','Creatinine'))
    print('UI full: six real formats, 27 local records, matching CSV/JSON/XLSX record IDs, searchable PDF.' )


def scope(folder):
    first, second = [check_json(p, notes=True) for p in files(folder,'json',2)]
    assert len(first['measurements']) == len(second['measurements']) == 1
    compare(first,second)
    assert first['measurements'] == second['measurements']
    for data in (first,second):
        r = data['measurements'][0]
        assert r['metric_id']=='UA' and r['source']['type']=='local' and r['value']==382
        assert r['note']=='Synthetic export note, not user data' and data['notes_included']
        assert not data['system_data_included']
    print('UI scope: selected today/UA/notes, repeated preset produces same data.')


def consent(folder):
    reports = [check_json(p) for p in files(folder,'json',2)]
    local, allowed = sorted(reports,key=lambda r:r['system_data_included'])
    assert not local['system_data_included'] and allowed['system_data_included']
    assert len(local['measurements']) == 27 and all(r['source']['type']=='local' for r in local['measurements'])
    provider = [r for r in allowed['measurements'] if r['source']['type']=='apple_health']
    assert len(provider) == 6, provider
    assert all(r['id'].startswith('test-health-') for r in provider)
    filtered = dict(allowed,measurements=[r for r in allowed['measurements'] if r['source']['type']=='local'])
    compare(local,filtered)
    print('UI consent: rejected export is local only; confirmed export adds exactly six mock provider records.')


def locales(folder):
    """The renderer fixture uses explicit report languages, independent of OS language."""
    base=pathlib.Path(folder)
    expected={
      'zh-Hans': ('健康+', '健康记录报告', '总览', '测量记录'),
      'zh-Hant': ('健康+', '健康記錄報告', '總覽', '測量記錄'),
      'en': ('HealthMore','Health records report','Overview','Measurements'),
      'ja': ('HealthMore','健康記録レポート','概要','測定記録'),
      'ko': ('HealthMore','건강 기록 보고서','개요','측정 기록'),
      'de': ('HealthMore','Gesundheitsbericht','Übersicht','Messwerte'),
    }
    ns={'m':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
    for tag,(brand,title,overview,records) in expected.items():
        prefix=base/('fixture-'+tag)
        md=prefix.with_suffix('.md').read_text(encoding='utf-8')
        assert md.startswith('# '+title+'\n') and ('\n'+brand+' · ') in md, tag
        if tag!='en': assert '| Date | Value | Source |' not in md,tag
        pdf=prefix.with_suffix('.pdf')
        swift='import Foundation;import PDFKit; print(PDFDocument(url:URL(fileURLWithPath:CommandLine.arguments[1]))?.string ?? "")'
        body=subprocess.check_output(['swift','-e',swift,str(pdf)],text=True)
        assert brand in body and title in body,tag
        xlsx=prefix.with_suffix('.xlsx');check_xlsx(xlsx)
        with zipfile.ZipFile(xlsx) as z:
            root=ET.fromstring(z.read('xl/workbook.xml'))
            names=[n.attrib['name'] for n in root.findall('.//m:sheet',ns)]
            assert names[:2]==[overview,records],(tag,names)
        print('Locale PASS:',tag,brand,title)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--full'); parser.add_argument('--scope'); parser.add_argument('--consent'); parser.add_argument('--locales')
    args=parser.parse_args()
    assert args.full or args.scope or args.consent or args.locales, 'at least one test directory required'
    for key,run in [('full',full),('scope',scope),('consent',consent),('locales',locales)]:
        if getattr(args,key):run(getattr(args,key))
if __name__=='__main__':main()
