#!/usr/bin/env python3
"""Notify IndexNow of explicitly selected canonical HealthMore pages after deployment."""
from pathlib import Path
from urllib.request import urlopen, Request
import argparse, json, re, xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parent.parent
BASE='https://healthmore.ct106.com'
KEY_URL=BASE+'/indexnow-key.txt'
HOST='healthmore.ct106.com'
ENDPOINT='https://api.indexnow.org/indexnow'

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('urls',nargs='*',help='Exact canonical URLs that changed')
    parser.add_argument('--all',action='store_true',help='Explicitly submit every current sitemap URL (only for a site-wide update)')
    args=parser.parse_args()
    namespace={'s':'http://www.sitemaps.org/schemas/sitemap/0.9'}
    canonical=[x.text for x in ET.parse(ROOT/'sitemap.xml').findall('s:url/s:loc',namespace)]
    assert len(set(canonical))==len(canonical) and all(x.startswith(BASE+'/') for x in canonical)
    urls=canonical if args.all else list(dict.fromkeys(args.urls))
    if not urls or (args.all and args.urls) or any(u not in canonical for u in urls):
        parser.error('Choose --all or exact changed canonical sitemap URLs')
    key=(ROOT/'indexnow-key.txt').read_text().strip()
    assert re.fullmatch(r'[a-f0-9]{32}',key)
    # Some public Cloudflare sites reject urllib's default Python UA. Verify the
    # normal HTTPS browser representation; the IndexNow service independently verifies.
    with urlopen(Request(KEY_URL,headers={'User-Agent':'Mozilla/5.0'}),timeout=20) as response:
        assert response.status==200 and response.geturl()==KEY_URL
        assert response.read().decode('utf-8').strip()==key,'Deployed verification key does not match'
    payload={'host':HOST,'key':key,'keyLocation':KEY_URL,'urlList':urls}
    request=Request(ENDPOINT,data=json.dumps(payload).encode('utf-8'),headers={'Content-Type':'application/json; charset=utf-8'},method='POST')
    with urlopen(request,timeout=30) as response:
        if response.status not in (200,202):raise RuntimeError(f'IndexNow HTTP {response.status}')
        print(f'IndexNow HTTP {response.status}: {len(urls)} canonical URLs submitted (receipt, not indexing assurance).')
if __name__=='__main__':main()
