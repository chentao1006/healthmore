from pathlib import Path
from html.parser import HTMLParser
from urllib.parse import urlsplit
import xml.etree.ElementTree as ET
import re, hashlib
ROOT=Path(__file__).resolve().parent.parent; SITE=ROOT
class Parser(HTMLParser):
 def __init__(self):super().__init__();self.refs=[];self.links=[];self.lang='';self.h1=0
 def handle_starttag(self,tag,attrs):
  a=dict(attrs)
  if tag=='html':self.lang=a.get('lang','')
  if tag=='h1':self.h1+=1
  if tag=='link':self.links.append(a)
  for k in ('href','src','srcset'):
   if k in a:self.refs.append(a[k])
locales=['zh-Hans','zh-Hant','en','ja','ko','de']; total=0
pages=[SITE/'index.html',SITE/'privacy.html']+[SITE/l/p/'index.html' for l in locales for p in ['','guide','privacy','support']]
for f in pages:
 p=Parser(); s=f.read_text();p.feed(s);assert p.h1==1 and p.lang in locales,f
 assert '<meta name="description"' in s and 'og:image' in s,f
 assert 'assets/icon-light.png' in s and 'assets/icon-dark.png' in s and 'assets/favicon-light.png' in s and 'assets/favicon-dark.png' in s,f
 assert len([l for l in p.links if l.get('rel')=='alternate'])==7,f
 assert len([l for l in p.links if l.get('rel')=='canonical'])==1,f
 assert 'location.replace' not in s or f==SITE/'index.html',f
 # Every OG image and homepage screenshot must point to this page's own language, not Chinese fallback.
 assert f'/assets/screenshots/{p.lang}/ios-08-summary.png' in s,f
 if f==SITE/'index.html' or f.parent.name in locales:
  shots=[r for r in p.refs if 'assets/screenshots/' in r]
  assert len(shots)==6 and all(f'assets/screenshots/{p.lang}/' in r for r in shots),(f,shots)
 for ref in p.refs:
  u=urlsplit(ref)
  if u.scheme or ref.startswith('#'):continue
  t=(f.parent/u.path).resolve();assert t.exists(),(f,ref)
  if t.is_dir():assert (t/'index.html').is_file(),(f,ref)
 assert not re.search(r'apps\.apple\.com|play\.google\.com|cloudflareinsights',s),f
 total+=1
assert total==26,total
for name in ('ios-08-summary','ios-11-detail','android-13-browse','android-34-backup'):
 hashes={hashlib.sha256((SITE/f'assets/screenshots/{l}/{name}.png').read_bytes()).hexdigest() for l in locales}
 assert len(hashes)==len(locales),(name,'localized screenshots were reused')
ns={'s':'http://www.sitemaps.org/schemas/sitemap/0.9'}; urls=ET.parse(SITE/'sitemap.xml').findall('s:url',ns); assert len(urls)==25
for k in locales:
 f=ROOT/('README.md' if k=='zh-Hans' else f'README.{k}.md');assert f.exists(),f
 assert 'docs/branding/icon-light.png' in f.read_text() and 'docs/branding/icon-dark.png' in f.read_text(),f
print('PASS: 26 HTML pages, all local links, 7 alternates, canonical/metadata, root-only language redirect, 25 sitemap entries, six README files; 24 distinct locale-matched native screenshots; no invented store links or trackers.')
