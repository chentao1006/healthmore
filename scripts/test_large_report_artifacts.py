#!/usr/bin/env python3
"""Verify no raw record is lost in the large synthetic export fixtures."""
import argparse,csv,json,pathlib,zipfile,xml.etree.ElementTree as ET

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--json',required=True);p.add_argument('--csv',required=True);p.add_argument('--xlsx',required=True);p.add_argument('--count',type=int,required=True);p.add_argument('--raw-sheet',type=int,default=2,help='1-based raw-record worksheet number')
    a=p.parse_args(); data=json.loads(pathlib.Path(a.json).read_text(encoding='utf-8'))
    assert data['format']=='healthmore.export' and data['schema_version']==1
    records=data['measurements']; assert len(records)==a.count,(len(records),a.count)
    expected={r['id']:(r['metric_id'],r['value'],r['unit']) for r in records}; assert len(expected)==a.count
    del records,data
    seen=set()
    with open(a.csv,encoding='utf-8-sig',newline='') as f:
        for r in csv.DictReader(f):
            k=r['record_id']; assert k not in seen and k in expected
            m,v,u=expected[k]; assert m==r['metric_id'] and float(r['value'])==v and u==r['unit'],k
            seen.add(k)
    assert len(seen)==a.count and seen==set(expected);del seen
    ns='{http://schemas.openxmlformats.org/spreadsheetml/2006/main}'
    with zipfile.ZipFile(a.xlsx) as z:
        assert z.testzip() is None, 'Invalid ZIP CRC'
        # The raw measurement sheet is stable at index 2, regardless of the
        # localized workbook sheet name. Work one row at a time, never expand sheet XML.
        seen=set();rows=0
        with z.open(f'xl/worksheets/sheet{a.raw_sheet}.xml') as f:
            for event,node in ET.iterparse(f,events=('end',)):
                if node.tag==ns+'row':
                    if rows:
                        cells=node.findall(ns+'c'); rid=''.join(cells[0].itertext()); assert rid in expected and rid not in seen,rid
                        seen.add(rid)
                    rows+=1;node.clear()
        assert rows==a.count+1 and seen==set(expected),(rows,len(seen),a.count)
    print(f'PASS: {a.count:,} unique raw records in JSON, CSV and XLSX, CSV exact values and units, valid ZIP CRC, no truncation.')
if __name__=='__main__':main()
