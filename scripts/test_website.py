"""Verify every crawlable page and image, metadata, locale cluster and download."""
from pathlib import Path
from html.parser import HTMLParser
from urllib.parse import urlsplit, urljoin
from html import unescape
import xml.etree.ElementTree as ET
import re, hashlib, json, subprocess, struct
from distribution_links import APPLE, PLAY, APK, STORE_STATUS, STORE_NAMES, direct_release
from website_content import L, REMINDERS, PUBLIC_SUPPLEMENT_COUNT, SOURCE_SUPPLEMENT_COUNT
from seo_content import SEO, LAB
from submission_health_policy import HEALTH_POLICY

ROOT=Path(__file__).resolve().parent.parent
SITE=ROOT
BASE='https://healthmore.ct106.com'
LOCALES=list(L)
ROUTES=['','guide','privacy','support','lab-results']
IMAGES=['ios-08-summary','ios-11-detail','android-13-browse','android-34-backup']
NS={'s':'http://www.sitemaps.org/schemas/sitemap/0.9','xhtml':'http://www.w3.org/1999/xhtml','image':'http://www.google.com/schemas/sitemap-image/1.1'}
class Parser(HTMLParser):
 def __init__(self):
  super().__init__();self.refs=[];self.links=[];self.meta={};self.lang='';self.h1=0;self.images=[];self.anchors=[]
 def handle_starttag(self,tag,attrs):
  a=dict(attrs)
  if tag=='html':self.lang=a.get('lang','')
  if tag=='h1':self.h1+=1
  if tag=='link':self.links.append(a)
  if tag=='meta':self.meta[a.get('name') or a.get('property')]=a.get('content')
  if tag=='img':self.images.append(a)
  if tag=='a':self.anchors.append(a)
  for k in ('href','src','srcset'):
   if k in a:self.refs.append(a[k])

assert (SITE/'CNAME').read_text().strip()=='healthmore.ct106.com'
robots=(SITE/'robots.txt').read_text()
assert f'Sitemap: {BASE}/sitemap.xml' in robots
assert all(f'Disallow: /{p}/' in robots for p in ('ios','android','shared','scripts','docs'))
assert 'Disallow: /assets' not in robots and 'Disallow: /download' not in robots
pages=[SITE/'index.html',SITE/'privacy.html']+[SITE/l/p/'index.html' for l in LOCALES for p in ROUTES]
canonical_pages={}; clusters={}; titles={}; descriptions={}; release=direct_release()
assert set(SEO)==set(LAB)==set(LOCALES)
for f in pages:
 p=Parser();s=f.read_text();p.feed(s)
 assert p.h1==1 and p.lang in LOCALES,f
 root=f==SITE/'index.html'; alias=f==SITE/'privacy.html'
 route='' if root or f.parent.name in LOCALES else ('privacy' if alias else f.parent.name)
 idx=ROUTES.index(route); path=(route+'/' if route else '')
 title=unescape(re.search(r'<title>([^<]*)</title>',s).group(1))
 assert title==STORE_NAMES.get(p.lang,'HealthMore')+' | '+SEO[p.lang][idx][0],(f,title)
 assert p.meta['description']==SEO[p.lang][idx][1],f
 assert p.meta['og:title']==p.meta['twitter:title']==title,f
 assert p.meta['og:description']==p.meta['twitter:description']==p.meta['description'],f
 assert 'index,follow' in p.meta['robots'],f
 assert '<h1>'+SEO[p.lang][idx][2]+'</h1>' in s,f
 assert 'assets/icon-light.png' in s and 'assets/icon-dark.png' in s and 'assets/favicon-light.png' in s and 'assets/favicon-dark.png' in s,f
 canon_links=[l['href'] for l in p.links if l.get('rel')=='canonical']
 assert canon_links==[BASE+'/' if root else BASE+'/'+p.lang+'/'+path],(f,canon_links)
 canon=canon_links[0]
 assert p.meta['og:url']==canon
 expected={locale:BASE+'/'+locale+'/'+path for locale in LOCALES}
 expected['x-default']=BASE+'/' if route=='' else BASE+'/en/'+path
 actual={l['hreflang']:l['href'] for l in p.links if l.get('rel')=='alternate'}
 assert actual==expected,(f,actual)
 assert len([l for l in p.links if l.get('rel')=='alternate'])==7,f
 if not alias:
  assert canon not in canonical_pages,f
  canonical_pages[canon]=f
  clusters[canon]=expected
  if not root:
   assert title not in titles,(f,titles.get(title))
   assert p.meta['description'] not in descriptions,(f,descriptions.get(p.meta['description']))
   titles[title]=f;descriptions[p.meta['description']]=f
 assert p.meta['og:site_name']=='HealthMore' and 'https://healthset.ct106.com' not in s,f
 assert '健康+' not in unescape(s),f
 assert p.meta['og:site_name']=='HealthMore',f
 if p.lang.startswith('zh'):
  assert '健康益' in unescape(s),f

 assert 'AppStats' not in s and 'cc.ct106.healthset' not in s and 'com.ct106.healthset' not in s,f
 assert s.count('https://static.cloudflareinsights.com/beacon.min.js')==1 and s.count('b5dd93110d1040ba8a8855440dcf1df1')==1,f
 if idx==2:assert 'com.ct106.healthmore' in s and 'update_android.json' in s and 'Cloudflare Web Analytics' in s,f
 if idx==2:
  for key in ('scope','system','delete'):
   assert HEALTH_POLICY[p.lang][key] in unescape(s),f
 if idx in (1,3):
  assert HEALTH_POLICY[p.lang]['guide'] in unescape(s),f

 if idx==1:assert '.healthmore' in s and '.healthset' in s,f
 if idx==1:
  title_reminder, feature_reminder, guide_reminder=REMINDERS[p.lang]
  assert title_reminder in s and guide_reminder in unescape(s),f

 assert 'location.replace' not in s or root,f
 assert p.meta['og:image']==BASE+'/assets/social/'+p.lang+'.jpg'
 assert p.meta['og:image']==p.meta['twitter:image'] and p.meta['og:image:alt']==LAB[p.lang]['image_alt']
 assert p.meta['og:image:width']=='1200' and p.meta['og:image:height']=='630' and p.meta['twitter:card']=='summary_large_image'
 schema=json.loads(re.search(r'<script type="application/ld\+json">(.*?)</script>',s).group(1))
 graph=schema['@graph'];webpage=next(x for x in graph if x['@type']=='WebPage')
 assert webpage['url']==canon and webpage['name']==title and webpage['description']==p.meta['description'] and webpage['inLanguage']==p.lang
 assert not any(k in s for k in ('"aggregateRating"','"reviewRating"','"ratingValue"')),f
 if idx==0:
  app=next(x for x in graph if 'SoftwareApplication' in x['@type'])
  assert app['name']==STORE_NAMES.get(p.lang,'HealthMore') and app['applicationCategory']=='HealthApplication'
  assert app['operatingSystem']==['iOS 17 or later','iPadOS 17 or later','Android 10 or later'] and app['isAccessibleForFree'] is True
  title_reminder, feature_reminder, guide_reminder=REMINDERS[p.lang]
  assert title_reminder in app['featureList'] and title_reminder in s and feature_reminder in unescape(s),f

  if release:assert app['offers']['price']=='0' and app['offers']['url']==APK and app['downloadUrl']==APK
  assert [r for r in p.refs if 'apps.apple.com' in r]==[APPLE],f
  assert [r for r in p.refs if 'play.google.com' in r]==[PLAY],f
  assert len([r for r in p.refs if 'assets/badges/' in r])==2,f
  assert STORE_STATUS[p.lang][1] not in s and 'download-status' not in s,f
  links=[r for r in p.refs if 'download/healthmore.apk' in r]
  assert len(links)==(1 if release else 0),f
  if release:assert links[0].endswith(f'?v={release["versionCode"]}'),f
 else:
  crumb=next(x for x in graph if x['@type']=='BreadcrumbList')
  assert crumb['itemListElement'][1]['item']==canon and crumb['itemListElement'][0]['item']==BASE+'/'+p.lang+'/'
  assert not re.search(r'apps\.apple\.com|play\.google\.com',s),f
 if idx in (0,1,3):
  assert BASE+'/'+p.lang+'/lab-results/' in {urljoin(canon,a.get('href','')) for a in p.anchors},f
 if idx==4:
  for section_title,body in LAB[p.lang]['sections']:
   assert section_title in s and len(body)>50,f
  assert BASE+'/'+p.lang+'/guide/' in {urljoin(canon,a.get('href','')) for a in p.anchors}
 for ref in p.refs:
  u=urlsplit(ref)
  if u.scheme or ref.startswith('#'):continue
  t=(f.parent/u.path).resolve();assert t.exists(),(f,ref)
  if t.is_dir():assert (t/'index.html').is_file(),(f,ref)
 # Check actual screenshots and lazy loading; distinct locales never reuse a fallback.
 shots=[r for r in p.refs if 'assets/screenshots/' in r]
 expected_shots=12 if idx==0 else (4 if idx==4 else 0)
 assert len(shots)==expected_shots and all(f'assets/screenshots/{p.lang}/' in r for r in shots),(f,shots)
 imgs=[a for a in p.images if 'assets/screenshots/' in a.get('src','')]
 for a in imgs:
  assert a.get('alt') and int(a['width'])>0 and int(a['height'])>0,f
  assert a.get('decoding')=='async'
 assert sum(a.get('loading')=='lazy' for a in imgs)==(4 if idx==0 else (2 if idx==4 else 0)),f
 assert sum(a.get('fetchpriority')=='high' for a in imgs)==(2 if idx==0 else 0),f

assert len(pages)==32 and len(canonical_pages)==31
for url,cluster in clusters.items():
 for alternate in cluster.values():
  assert alternate in clusters,(url,alternate)
  assert clusters[alternate]==cluster,(url,alternate)
urls=ET.parse(SITE/'sitemap.xml').findall('s:url',NS)
assert len(urls)==31
assert {u.find('s:loc',NS).text for u in urls}==set(canonical_pages)
for node in urls:
 url=node.find('s:loc',NS).text
 assert {x.attrib['hreflang']:x.attrib['href'] for x in node.findall('xhtml:link',NS)}==clusters[url]
 for img in node.findall('image:image/image:loc',NS):
  assert (SITE/urlsplit(img.text).path.lstrip('/')).is_file(),img.text
for l in LOCALES:
 for name in IMAGES:
  png=SITE/f'assets/screenshots/{l}/{name}.png'
  webp=png.with_suffix('.webp')
  assert webp.stat().st_size < png.stat().st_size,(l,name)
  assert webp.read_bytes()[0:4]==b'RIFF' and webp.read_bytes()[8:12]==b'WEBP'
  # webpinfo decodes the bitstream structure and verifies lossless VP8L payload.
  output=subprocess.check_output(['webpinfo',str(webp)],text=True)
  assert 'VP8L' in output,(l,name)
 for name in IMAGES:
  hashes={hashlib.sha256((SITE/f'assets/screenshots/{k}/{name}.png').read_bytes()).hexdigest() for k in LOCALES}
  assert len(hashes)==len(LOCALES),(name,'localized screenshots were reused')
 share=SITE/f'assets/social/{l}.jpg'
 dimensions=subprocess.check_output(['sips','-g','pixelWidth','-g','pixelHeight',str(share)],text=True)
 assert 'pixelWidth: 1200' in dimensions and 'pixelHeight: 630' in dimensions,l
 f=ROOT/('README.md' if l=='zh-Hans' else f'README.{l}.md')
 s=f.read_text()
 assert 'docs/branding/icon-readme.png' in s and 'docs/branding/icon-dark.png' not in s and 'prefers-color-scheme' not in s.splitlines()[0],f
 assert s.count(APPLE)==1 and s.count(PLAY)==1,f
 assert 'update_android.json' in s and STORE_STATUS[l][1] in s,f
 assert (APK in s)==bool(release),f
 assert '健康+' not in s,f
 assert str(PUBLIC_SUPPLEMENT_COUNT) in s,f
 if SOURCE_SUPPLEMENT_COUNT>PUBLIC_SUPPLEMENT_COUNT:assert str(SOURCE_SUPPLEMENT_COUNT) in s,f
 assert REMINDERS[l][0] in s and REMINDERS[l][2] in s,f
 assert HEALTH_POLICY[l]['guide'] in s,f

catalog=json.loads((SITE/'shared/metrics/v1.json').read_text())
supplemental={x['id'] for x in catalog if x.get('supplemental')}
assert len(supplemental)==SOURCE_SUPPLEMENT_COUNT
assert SOURCE_SUPPLEMENT_COUNT>=PUBLIC_SUPPLEMENT_COUNT==100
assert SOURCE_SUPPLEMENT_COUNT==100
assert {'UA','Cr','ALT','AST','GGT','TC','TG','HDL-C','LDL-C','WBC','RBC','HGB','PLT','CRP','FER'}<=supplemental
print('PASS: 32 pages, 31 canonical sitemap URLs, reciprocal hreflang and x-default, unique localized metadata, factual software/breadcrumb schema, 6 verified lab guides, 24 lossless WebP screenshots with PNG fallback, six 1200x630 share images, existing store/APK links and privacy.')
