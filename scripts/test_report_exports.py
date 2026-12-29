#!/usr/bin/env python3
"""Validate HealthMore report artifacts and compare stable semantics across platforms."""
import argparse
import csv
import datetime as dt
import json
import math
import pathlib
import struct
import zipfile
import xml.etree.ElementTree as ET
from zoneinfo import ZoneInfo

ROOT=pathlib.Path(__file__).resolve().parents[1]
CATALOG={r["id"]:r for r in json.loads((ROOT/"shared/metrics/v1.json").read_text())}
KEYS=["record_id","metric_id","metric_name","category","measured_at","timezone","value_type","value","unit",
      "normalized_value","normalized_unit","secondary_value","secondary_normalized_value","condition","source","aggregation"]
SOURCES={"local","apple_health","health_connect"}

def parse_date(v):
    d=dt.datetime.fromisoformat(v.replace("Z","+00:00"))
    assert d.tzinfo is not None, v
    return d.astimezone(dt.timezone.utc)

def finite(v):
    return type(v) in (int,float) and math.isfinite(v)

def check_json(path,notes=False):
    data=json.loads(pathlib.Path(path).read_text(encoding="utf-8-sig"),parse_constant=lambda s:(_ for _ in ()).throw(ValueError(s)))
    assert data["format"]=="healthmore.export" and data["schema_version"]==1
    parse_date(data["exported_at"]); ZoneInfo(data["timezone"])
    assert isinstance(data["locale"],str) and data["locale"]
    models={x["id"]:x for x in data["metrics"]}
    assert len(models)==len(data["metrics"])
    for k,m in models.items():
        assert m["value_type"]=="decimal" and isinstance(m["name"],str)
        if k in CATALOG:
            assert m["canonical_unit"]==CATALOG[k]["unit"]
            assert m["category"]==CATALOG[k].get("groupKey",CATALOG[k]["group"][2])
    seen=set()
    for row in data["measurements"]:
        k=row["metric_id"]; m=models[k]; src=row["source"]["type"]
        assert src in SOURCES and row["aggregation"] in {"raw","daily_total"}
        ident=(src,row["id"])
        assert ident not in seen, f"duplicate record: {ident}"
        seen.add(ident)
        parse_date(row["measured_at"])
        if row.get("timezone") is not None: ZoneInfo(row["timezone"])
        assert finite(row["value"]) and finite(row["normalized_value"])
        assert row["normalized_unit"]==m["canonical_unit"]
        if k in CATALOG:
            factors=CATALOG[k]["factors"]
            assert row["unit"] in factors
            factor=factors[row["unit"]]
        else:
            assert row["unit"]==m["canonical_unit"]
            factor=1
        assert math.isclose(row["value"]*factor,row["normalized_value"],rel_tol=1e-12,abs_tol=1e-12)
        if row.get("secondary_value") is not None:
            assert finite(row["secondary_value"]) and finite(row["secondary_normalized_value"])
            assert math.isclose(row["secondary_value"]*factor,row["secondary_normalized_value"],rel_tol=1e-12,abs_tol=1e-12)
        if not notes: assert row.get("note") in (None,""), "notes included without opt-in"
        for field in ("reference_range","batch_id"):
            assert row.get(field) is None,"unsupported field in current database: "+field
    print(f"JSON PASS: {len(models)} metrics, {len(seen)} unique source/record IDs")
    return data

def rows_for_comparison(data):
    result={}
    for r in data["measurements"]:
        key=(r["source"]["type"],r["id"].lower() if r["source"]["type"]=="local" else r["id"])
        result[key]=(r["metric_id"],parse_date(r["measured_at"]),r["value"],r["unit"],r["normalized_value"],
                     r["normalized_unit"],r.get("secondary_value"),r.get("secondary_normalized_value"),
                     (r.get("condition") or {}).get("meal_context"),r["aggregation"])
    return result

def compare(a,b):
    a,b=rows_for_comparison(a),rows_for_comparison(b)
    assert a.keys()==b.keys(),f"record ID differences: {a.keys() ^ b.keys()}"
    for k in a:
        for x,y in zip(a[k],b[k]):
            if finite(x) and finite(y): assert math.isclose(x,y,rel_tol=1e-12,abs_tol=1e-12),(k,x,y)
            else: assert x==y,(k,x,y)
    print("Cross-platform JSON semantic PASS")

def check_csv(path,notes=False,data=None):
    p=pathlib.Path(path); assert p.read_bytes().startswith(b"\xef\xbb\xbf"), "CSV must contain BOM"
    with p.open(encoding="utf-8-sig",newline="") as f:
        reader=csv.DictReader(f); fields=reader.fieldnames; rows=list(reader)
    assert all(k in fields for k in KEYS),f"missing fields: {set(KEYS)-set(fields)}"
    seen=set()
    for r in rows:
        ident=(r["source"],r["record_id"])
        assert ident not in seen,ident; seen.add(ident)
        assert r["source"] in SOURCES; parse_date(r["measured_at"])
        assert all(math.isfinite(float(r[k])) for k in ("value","normalized_value"))
        if not notes: assert not r.get("note"),"notes included without opt-in"
        for key in ("metric_name","note"):
            s=r.get(key,""); assert not s.startswith(("=","+","-","@","\t","\r")),f"formula risk in {key}"
    if data is not None:
        expected=rows_for_comparison(data)
        assert {(s,i.lower() if s=="local" else i) for s,i in seen}==expected.keys()
        for r in rows:
            key=(r["source"],r["record_id"].lower() if r["source"]=="local" else r["record_id"])
            x=expected[key]; assert r["metric_id"]==x[0] and parse_date(r["measured_at"])==x[1]
            assert math.isclose(float(r["value"]),x[2],rel_tol=1e-12)
            assert r["unit"]==x[3] and math.isclose(float(r["normalized_value"]),x[4],rel_tol=1e-12)
    print(f"CSV PASS: {len(rows)} rows, UTF-8 BOM, stable long fields")

def check_xlsx(path):
    with zipfile.ZipFile(path) as z:
        assert z.testzip() is None and all(not p.startswith("/") and ".." not in pathlib.PurePosixPath(p).parts for p in z.namelist())
        assert {"[Content_Types].xml","_rels/.rels","xl/workbook.xml","xl/_rels/workbook.xml.rels"}<=set(z.namelist())
        root=ET.fromstring(z.read("xl/workbook.xml")); ns={"m":"http://schemas.openxmlformats.org/spreadsheetml/2006/main"}
        names=[x.attrib["name"] for x in root.findall(".//m:sheet",ns)]
        assert names and len(set(n.casefold() for n in names))==len(names) and all(len(n)<=31 and not set("[]:*?/\\")&set(n) for n in names)
        sheets=[n for n in z.namelist() if n.startswith("xl/worksheets/sheet") and n.endswith(".xml")]
        assert len(sheets)==len(names)
        cells=0
        for sheet in sheets:
            x=ET.fromstring(z.read(sheet))
            assert not x.findall(".//m:f",ns),"unexpected formula in exported cell"
            cells+=len(x.findall(".//m:c",ns))
        print(f"XLSX PASS: valid OOXML ZIP and XML, {len(names)} sheets, {cells} cells")

def check_png(path):
    p=pathlib.Path(path)
    with p.open("rb") as f:
        assert f.read(8)==b"\x89PNG\r\n\x1a\n"
        assert struct.unpack(">I",f.read(4))[0]==13 and f.read(4)==b"IHDR"
        w,h=struct.unpack(">II",f.read(8));assert w>=600 and h>=300
    print(f"PNG PASS: {w}x{h} (visual clipping still requires inspection)")

def main():
    p=argparse.ArgumentParser()
    for arg in ("json","compare","csv","xlsx","png"):p.add_argument("--"+arg)
    p.add_argument("--allow-notes",action="store_true")
    o=p.parse_args()
    data=check_json(o.json or ROOT/"shared/export/fixture.json",o.allow_notes)
    if o.compare:compare(data,check_json(o.compare,o.allow_notes))
    if o.csv:check_csv(o.csv,o.allow_notes,data if o.json else None)
    if o.xlsx:check_xlsx(o.xlsx)
    if o.png:check_png(o.png)

if __name__=="__main__":main()
