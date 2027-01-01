"""Verify every crawlable page and image, metadata, locale cluster and download."""
from pathlib import Path
from html.parser import HTMLParser
from urllib.parse import urlsplit, urljoin
from html import unescape
import xml.etree.ElementTree as ET
import re, hashlib, json, subprocess, struct
from distribution_links import APPLE, PLAY, APK, STORE_STATUS, STORE_NAMES, direct_release
from website_content import L, REMINDERS, PUBLIC_SUPPLEMENT_COUNT, SOURCE_SUPPLEMENT_COUNT
from seo_content import SEO, LAB, SOCIAL
from submission_health_policy import HEALTH_POLICY

ROOT=Path(__file__).resolve().parent.parent
SITE=ROOT
BASE='https://healthmore.ct106.com'
LOCALES=list(L)
from blog_content import BLOG, POSTS, PAGES, CORE_PAGES, DOWNLOAD_CTA, metadata
ROUTES=[x.rstrip('/') for x in PAGES]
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
assert set(SEO)==set(LAB)==set(SOCIAL)==set(LOCALES)
icon_source=ROOT/'ios/HealthMore/Assets.xcassets/AppIcon.appiconset/AppIcon-Light.png'
share_path='assets/social/app-icon-'+hashlib.sha256(icon_source.read_bytes()).hexdigest()[:12]+'.png'
share_url=BASE+'/'+share_path
for f in pages:
 p=Parser();s=f.read_text();p.feed(s)
 assert p.h1==1 and p.lang in LOCALES,f
 root=f==SITE/'index.html'; alias=f==SITE/'privacy.html'
 route='' if root else ('privacy' if alias else '/'.join(f.relative_to(SITE).parts[1:-1]))
 idx=ROUTES.index(route); path=(route+'/' if route else '')
 is_blog=idx>=len(CORE_PAGES); page_meta=metadata(p.lang,path) if is_blog else SEO[p.lang][idx]
 title=unescape(re.search(r'<title>([^<]*)</title>',s).group(1))
 assert title==L[p.lang]['name']+' | '+page_meta[0],(f,title)
 assert p.meta['description']==page_meta[1],f
 home_title,icon_label,summaries=SOCIAL[p.lang]
 expected_share_title=home_title if idx==0 else L[p.lang]['name']+' - '+(L[p.lang]['nav'][idx] if idx<4 else page_meta[2])
 assert p.meta['og:title']==p.meta['twitter:title']==expected_share_title,f
 assert p.meta['og:description']==p.meta['twitter:description']==(page_meta[1] if is_blog else summaries[idx]),f
 assert len(page_meta[1] if is_blog else summaries[idx])<=160,f
 assert 'index,follow' in p.meta['robots'],f
 assert '<h1>'+(BLOG[p.lang][0] if path=='blog/' else page_meta[2])+'</h1>' in s,f
 assert 'assets/icon-light.png' in s and 'assets/icon-dark.png' in s and 'assets/favicon-light.png' in s and 'assets/favicon-dark.png' in s,f
 canon_links=[l['href'] for l in p.links if l.get('rel')=='canonical']
 assert canon_links==[BASE+'/' if root else BASE+'/'+p.lang+'/'+path],(f,canon_links)
 canon=canon_links[0]
 assert p.meta['og:url']==canon
 expected={locale:BASE+'/'+locale+'/'+path for locale in LOCALES}
 expected['x-default']=BASE+'/' if route=='' else BASE+'/en/'+path
 actual={l['hreflang']:l['href'] for l in p.links if l.get('rel')=='alternate'}
 assert actual==expected,(f,actual)
 assert len([l for l in p.links if l.get('rel')=='alternate'])==len(LOCALES)+1,f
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
  assert L[p.lang]['name'] in unescape(s),f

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
 assert p.meta['og:image']==p.meta['og:image:secure_url']==p.meta['twitter:image']==share_url,f
 assert p.meta['og:image:alt']==p.meta['twitter:image:alt']==L[p.lang]['name']+' '+icon_label,f
 assert p.meta['og:image:type']=='image/png' and p.meta['og:image:width']=='512' and p.meta['og:image:height']=='512' and p.meta['twitter:card']=='summary'
 assert [x['href'] for x in p.links if x.get('rel')=='image_src']==[share_url],f
 schema=json.loads(re.search(r'<script type="application/ld\+json">(.*?)</script>',s).group(1))
 graph=schema['@graph'];webpage=next(x for x in graph if 'WebPage' in x['@type'])
 assert webpage['url']==canon and webpage['name']==title and webpage['description']==p.meta['description'] and webpage['inLanguage']==p.lang
 assert webpage['primaryImageOfPage']['url']==share_url and webpage['primaryImageOfPage']['width']==webpage['primaryImageOfPage']['height']==512,f
 assert not any(k in s for k in ('"aggregateRating"','"reviewRating"','"ratingValue"')),f
 if idx==0:
  app=next(x for x in graph if 'SoftwareApplication' in x['@type'])
  assert app['image']==share_url,f
  assert app['name']==STORE_NAMES.get(p.lang,'HealthMore') and app['applicationCategory']=='HealthApplication'
  assert app['operatingSystem']==['iOS 17 or later','iPadOS 17 or later','Android 10 or later'] and app['isAccessibleForFree'] is True
  title_reminder, feature_reminder, guide_reminder=REMINDERS[p.lang]
  assert title_reminder in app['featureList'] and title_reminder in s and feature_reminder in unescape(s),f

  if release:assert app['offers']['price']=='0' and app['offers']['url']==APK and app['downloadUrl']==APK
  assert [r for r in p.refs if 'apps.apple.com' in r]==[APPLE],f
  assert [r for r in p.refs if 'play.google.com' in r]==[PLAY],f
  assert len([r for r in p.refs if 'assets/badges/' in r])==2,f
  if p.lang!='en':
   code={'zh-Hans':'zh-cn','zh-Hant':'zh-tw'}.get(p.lang,p.lang)
   assert any(r.endswith(f'app-store-{code}.svg') for r in p.refs), f
   assert any(r.endswith(f'google-play-{code}.png') for r in p.refs), f

  assert STORE_STATUS[p.lang][1] not in s and 'download-status' not in s,f
  links=[r for r in p.refs if 'download/healthmore.apk' in r]
  assert len(links)==(1 if release else 0),f
  if release:assert links[0].endswith(f'?v={release["versionCode"]}'),f
 else:
  crumb=next(x for x in graph if x['@type']=='BreadcrumbList')
  assert crumb['itemListElement'][-1]['item']==canon and crumb['itemListElement'][0]['item']==BASE+'/'+p.lang+'/'
  if is_blog:
   assert crumb['itemListElement'][1]['item']==BASE+'/'+p.lang+'/blog/' and crumb['itemListElement'][1]['name']==BLOG[p.lang][0],f
   assert len(crumb['itemListElement'])==(2 if path=='blog/' else 3),f
   assert [item['position'] for item in crumb['itemListElement']]==list(range(1,len(crumb['itemListElement'])+1)),f
   publisher=next(x for x in graph if x['@type']=='Organization')
   assert publisher['name']==L[p.lang]['name'] and publisher['url']==BASE+'/' and publisher['logo']['url']==share_url,f
  if not (is_blog and path!='blog/'):assert not re.search(r'apps\.apple\.com|play\.google\.com',s),f
 if idx in (0,1,3):
  assert BASE+'/'+p.lang+'/lab-results/' in {urljoin(canon,a.get('href','')) for a in p.anchors},f
 if idx==4:
  for section_title,body in LAB[p.lang]['sections']:
   assert section_title in s and len(body)>50,f
  assert BASE+'/'+p.lang+'/guide/' in {urljoin(canon,a.get('href','')) for a in p.anchors}
 assert BASE+'/'+p.lang+'/blog/' in {urljoin(BASE+'/privacy.html' if alias else canon,a.get('href','')) for a in p.anchors},f
 if is_blog:
  assert 'class="blog-main"' in s and '20270101-blog-v2' in s,f
 if is_blog and path=='blog/':
  assert 'class="blog-list"' in s and s.count('class="blog-card"')==len(POSTS),f
  assert p.meta['og:type']=='website' and 'article:published_time' not in p.meta and 'CollectionPage' in webpage['@type'],f
  blog=next(x for x in graph if x['@type']=='Blog')
  assert blog['url']==canon and blog['inLanguage']==p.lang and blog['publisher']['@id']==publisher['@id'] and webpage['mainEntity']['@id']==blog['@id'],f
  assert {x['url'] for x in blog['blogPost']}=={canon+slug+'/' for slug in POSTS},f
  for slug,post in POSTS.items():
   abstract=post['abstracts'][p.lang]
   assert '<p class="blog-excerpt">'+abstract.replace('&','&amp;').replace('<','&lt;').replace('>','&gt;')+'</p>' in s,f
   if p.lang in ('zh-Hans','zh-Hant'):
    assert len(re.findall(r'[\u3400-\u9fff]',abstract))>=200,(f,'Chinese summary below 200 characters')
   elif p.lang=='ja':assert len(abstract)>=350,f
   elif p.lang=='ko':assert len(abstract)>=350,f
   else:assert len(abstract.split())>=150,(f,len(abstract.split()))
   assert BASE+'/'+p.lang+'/blog/'+slug+'/' in {urljoin(canon,a.get('href','')) for a in p.anchors},f
 elif is_blog:
  article=next(x for x in graph if x['@type']=='BlogPosting')
  from distribution_links import website_links
  assert '<div class="blog-download" id="download">'+website_links(p.lang,'../../../',DOWNLOAD_CTA[p.lang])+'</div></section>' in s,f
  assert [r for r in p.refs if 'apps.apple.com' in r]==[APPLE],f
  assert [r for r in p.refs if 'play.google.com' in r]==[PLAY],f
  apk=[r for r in p.refs if 'download/healthmore.apk' in r]
  assert len(apk)==(1 if release else 0),f
  assert len([r for r in p.refs if 'assets/badges/' in r])==2,f
  assert article['headline']==page_meta[2] and article['datePublished']==POSTS[path.split('/')[1]]['date'],f
  assert p.meta['og:type']=='article' and p.meta['article:published_time']==article['datePublished'],f
  assert article['inLanguage']==p.lang and article['url']==canon and article['mainEntityOfPage']['@id']==webpage['@id'] and webpage['mainEntity']['@id']==article['@id'],f
  assert article['author']['@type']=='Organization' and article['author']['name']==L[p.lang]['name'] and article['author']['@id']==publisher['@id']==article['publisher']['@id'],f
  assert article['image']['url']==share_url and article['isPartOf']['url']==BASE+'/'+p.lang+'/blog/',f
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

assert len(pages)==2+len(PAGES)*len(LOCALES) and len(canonical_pages)==1+len(PAGES)*len(LOCALES)
for url,cluster in clusters.items():
 for alternate in cluster.values():
  assert alternate in clusters,(url,alternate)
  assert clusters[alternate]==cluster,(url,alternate)
urls=ET.parse(SITE/'sitemap.xml').findall('s:url',NS)
assert len(urls)==1+len(PAGES)*len(LOCALES)
assert {u.find('s:loc',NS).text for u in urls}==set(canonical_pages)
for node in urls:
 url=node.find('s:loc',NS).text
 if '/blog/' in url:
  route=url.split('/blog/',1)[1];expected_date=max(post['date'] for post in POSTS.values()) if not route else POSTS[route.rstrip('/')]['date']
  assert node.find('s:lastmod',NS).text==expected_date,url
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
 assert (SITE/f'assets/social/{l}.jpg').is_file(),l # Preserve cached legacy URLs.
 f=ROOT/('README.md' if l=='zh-Hans' else f'README.{l}.md')
 s=f.read_text()
 assert 'docs/branding/icon-readme.png' in s and 'docs/branding/icon-dark.png' not in s and 'prefers-color-scheme' not in s.splitlines()[0],f
 assert s.count(APPLE)==1 and s.count(PLAY)==1,f
 assert 'update_android.json' in s and STORE_STATUS[l][1] in s,f
 if l!='en':
  code={'zh-Hans':'zh-cn','zh-Hant':'zh-tw'}.get(l,l)
  assert f'assets/badges/app-store-{code}.svg' in s,f
  assert f'assets/badges/google-play-{code}.png' in s,f
 assert (APK in s)==bool(release),f
 assert '健康+' not in s,f
 assert str(PUBLIC_SUPPLEMENT_COUNT) in s,f
 if SOURCE_SUPPLEMENT_COUNT>PUBLIC_SUPPLEMENT_COUNT:assert str(SOURCE_SUPPLEMENT_COUNT) in s,f
 assert REMINDERS[l][0] in s and REMINDERS[l][2] in s,f
 assert HEALTH_POLICY[l]['guide'] in s,f

share=SITE/share_path
assert share.read_bytes()[:8]==b'\x89PNG\r\n\x1a\n' and share.stat().st_size<500000
dimensions=subprocess.check_output(['sips','-g','pixelWidth','-g','pixelHeight','-g','hasAlpha',str(share)],text=True)
assert 'pixelWidth: 512' in dimensions and 'pixelHeight: 512' in dimensions and 'hasAlpha: no' in dimensions

catalog=json.loads((SITE/'shared/metrics/v1.json').read_text())
supplemental={x['id'] for x in catalog if x.get('supplemental')}
assert len(supplemental)==SOURCE_SUPPLEMENT_COUNT
assert SOURCE_SUPPLEMENT_COUNT>=PUBLIC_SUPPLEMENT_COUNT==100
assert SOURCE_SUPPLEMENT_COUNT==100
assert {'UA','Cr','ALT','AST','GGT','TC','TG','HDL-C','LDL-C','WBC','RBC','HGB','PLT','CRP','FER'}<=supplemental
print(f'PASS: {len(pages)} pages, {len(urls)} canonical URLs, {len(LOCALES)} verified locales, reciprocal hreflang, metadata, official download links, privacy and real localized screenshots.')
