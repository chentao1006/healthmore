from pathlib import Path
from html.parser import HTMLParser
from urllib.parse import urlsplit
import xml.etree.ElementTree as ET
import re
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
 for ref in p.refs:
  u=urlsplit(ref)
  if u.scheme or ref.startswith('#'):continue
  t=(f.parent/u.path).resolve();assert t.exists(),(f,ref)
  if t.is_dir():assert (t/'index.html').is_file(),(f,ref)
 assert not re.search(r'apps\.apple\.com|play\.google\.com|cloudflareinsights',s),f
 total+=1
assert total==26,total
ns={'s':'http://www.sitemaps.org/schemas/sitemap/0.9'}; urls=ET.parse(SITE/'sitemap.xml').findall('s:url',ns); assert len(urls)==25
for k in locales:
 f=ROOT/('README.md' if k=='zh-Hans' else f'README.{k}.md');assert f.exists(),f
 assert 'docs/branding/icon-light.png' in f.read_text() and 'docs/branding/icon-dark.png' in f.read_text(),f
print('PASS: 26 HTML pages, all local links, 7 alternates, canonical/metadata, root-only language redirect, 25 sitemap entries, six README files; no invented store links or trackers.')
