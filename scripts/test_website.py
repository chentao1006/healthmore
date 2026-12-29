from pathlib import Path
from html.parser import HTMLParser
from urllib.parse import urlsplit
import xml.etree.ElementTree as ET
import re, hashlib
from distribution_links import APPLE, PLAY, APK, STORE_STATUS, STORE_NAMES, direct_release
from website_content import L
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
BASE='https://healthmore.ct106.com'
assert (SITE/'CNAME').read_text().strip()=='healthmore.ct106.com'
assert f'Sitemap: {BASE}/sitemap.xml' in (SITE/'robots.txt').read_text()
pages=[SITE/'index.html',SITE/'privacy.html']+[SITE/l/p/'index.html' for l in locales for p in ['','guide','privacy','support']]
for f in pages:
 p=Parser(); s=f.read_text();p.feed(s);assert p.h1==1 and p.lang in locales,f
 assert '<meta name="description"' in s and 'og:image' in s,f
 from html import unescape
 title=unescape(re.search(r'<title>([^<]*)</title>',s).group(1))
 expected_prefix=STORE_NAMES.get(p.lang,'HealthMore')+' | '
 assert title.startswith(expected_prefix),(f,title)
 for name in ('property="og:title"','name="twitter:title"'):
  assert unescape(re.search(r'<meta '+name+r' content="([^"]*)"',s).group(1))==title,(f,name)

 assert 'assets/icon-light.png' in s and 'assets/icon-dark.png' in s and 'assets/favicon-light.png' in s and 'assets/favicon-dark.png' in s,f
 assert len([l for l in p.links if l.get('rel')=='alternate'])==7,f
 assert len([l for l in p.links if l.get('rel')=='canonical'])==1,f
 canon=[l['href'] for l in p.links if l.get('rel')=='canonical'][0]
 assert canon.startswith(BASE+'/'),(f,canon)
 assert all(l['href'].startswith(BASE+'/') for l in p.links if l.get('rel')=='alternate'),f
 assert 'property="og:site_name" content="HealthMore"' in s and 'https://healthset.ct106.com' not in s,f
 assert 'AppStats' not in s and 'cc.ct106.healthset' not in s and 'com.ct106.healthset' not in s,f
 if f.name=='privacy.html' or f.parent.name=='privacy':assert 'com.ct106.healthmore' in s,f
 if f.parent.name=='guide':assert '.healthmore' in s and '.healthset' in s,f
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
 assert 'cloudflareinsights' not in s,f
 is_home=f==SITE/'index.html' or f.parent.name in locales
 if is_home:
  assert [r for r in p.refs if 'apps.apple.com' in r]==[APPLE],f
  assert [r for r in p.refs if 'play.google.com' in r]==[PLAY],f
  assert len([r for r in p.refs if 'assets/badges/' in r])==2,f
  assert STORE_STATUS[p.lang][1] not in s and 'download-status' not in s,f
  release=direct_release()
  links=[r for r in p.refs if 'download/healthmore.apk' in r]
  assert len(links)==(1 if release else 0),f
  if release: assert links[0].endswith(f'?v={release["versionCode"]}'),f
 else:
  assert not re.search(r'apps\.apple\.com|play\.google\.com',s),f
 if f.name=='privacy.html' or f.parent.name in ['privacy','guide','support']:
  assert ('update_android.json' in s if f.name=='privacy.html' or f.parent.name=='privacy' else True),f
 total+=1
assert total==26,total
for name in ('ios-08-summary','ios-11-detail','android-13-browse','android-34-backup'):
 hashes={hashlib.sha256((SITE/f'assets/screenshots/{l}/{name}.png').read_bytes()).hexdigest() for l in locales}
 assert len(hashes)==len(locales),(name,'localized screenshots were reused')
ns={'s':'http://www.sitemaps.org/schemas/sitemap/0.9'}; urls=ET.parse(SITE/'sitemap.xml').findall('s:url',ns); assert len(urls)==25
assert all(u.find('s:loc',ns).text.startswith(BASE+'/') for u in urls)
for k in locales:
 f=ROOT/('README.md' if k=='zh-Hans' else f'README.{k}.md');assert f.exists(),f
 s=f.read_text()
 assert 'docs/branding/icon-light.png' in s and 'docs/branding/icon-dark.png' in s,f
 assert s.count(APPLE)==1 and s.count(PLAY)==1,f
 assert 'update_android.json' in s and STORE_STATUS[k][1] in s,f
 assert (APK in s)==bool(direct_release()),f
print('PASS: 26 HTML pages, all local links, 7 alternates, canonical/metadata, root-only language redirect, 25 sitemap entries, six README files; 24 distinct locale-matched native screenshots; verified store destinations, no website review status, product-first titles, conditional direct APK, no trackers.')
