#!/usr/bin/env python3
from pathlib import Path
from html import escape as E
from xml.sax.saxutils import escape as X
import shutil, os, json
from website_content import L
from distribution_links import website_links, STORE_NAMES
ROOT=Path(__file__).resolve().parent.parent
SITE=ROOT; BASE=os.environ.get('HEALTHMORE_SITE_URL','https://healthmore.ct106.com').rstrip('/')
PAGES=['','guide/','privacy/','support/']
IMAGES=[('ios','08-summary'),('ios','11-detail'),('android','13-browse'),('android','34-backup')]
(SITE/'assets').mkdir(exist_ok=True)
def image_path(locale,plat,img):
 return f'assets/screenshots/{locale}/{plat}-{img}.png'
# Each language uses actual matching native captures, including the root's English fallback.
for locale in L:
 for plat,img in IMAGES:
  source=ROOT/'docs/website-screenshots'/locale/plat/(img+'.png')
  target=SITE/image_path(locale,plat,img)
  target.parent.mkdir(parents=True,exist_ok=True)
  shutil.copy2(source,target)
# Preserve older direct image URLs for cached website/OG cards; the current pages never use these aliases.
for plat,img in IMAGES:
 shutil.copy2(SITE/image_path('zh-Hans',plat,img),SITE/'assets'/f'{plat}-{img}.png')
for name in ('icon-light.png','icon-dark.png','favicon-light.png','favicon-dark.png'):
 shutil.copy2(ROOT/'docs/branding'/name,SITE/'assets'/name)
# Root selects first supported browser language; explicit locale pages never redirect.
JS='''<script>(()=>{try{const a=['zh-Hans','zh-Hant','en','ja','ko','de'];const q=new URLSearchParams(location.search).get('lang');const map=x=>{if(!x)return '';let s=x.toLowerCase();if(s.startsWith('zh'))return /hant|tw|hk|mo/.test(s)?'zh-Hant':'zh-Hans';return a.find(y=>y.toLowerCase()===s||y.toLowerCase()===s.split('-')[0])||''};let l=map(q)||map(localStorage.getItem('healthmore-language'))||map(localStorage.getItem('healthset-language'))||(navigator.languages||[navigator.language]).map(map).find(Boolean)||'en';location.replace('./'+l+'/'+location.hash)}catch(e){}})()</script>'''
REMEMBER='''<script>document.querySelectorAll('[data-language]').forEach(a=>a.addEventListener('click',()=>{try{localStorage.setItem('healthmore-language',a.dataset.language)}catch(e){}}))</script>'''
def cards(items, cls='cards'):
 return '<div class="'+cls+'">'+''.join(f'<article><h3>{E(t)}</h3><p>{E(b)}</p></article>' for t,b in items)+'</div>'
def page(locale,i,root=False,alias=False):
 d=L[locale]; name=d['name']; title=(d['headline'] if i==0 else d['nav'][i])+' | '+name+' HealthMore' if name!='HealthMore' else (d['headline'] if i==0 else d['nav'][i])+' | HealthMore'; desc=d['intro'] if i==0 else d['nav'][i]+' · '+d['intro']; prefix='../' if root else ('../' if i==0 or alias else '../../'); prefix='' if root or alias else prefix
 href=lambda lang,j: prefix+lang+'/'+PAGES[j]
 canon=BASE+'/' if root else BASE+'/'+locale+'/'+PAGES[i]
 alternates=''.join(f'<link rel="alternate" hreflang="{x}" href="{BASE}/{x}/{PAGES[i]}">' for x in L)+f'<link rel="alternate" hreflang="x-default" href="{BASE}/{"" if i==0 else "en/"+PAGES[i]}">'
 nav=''.join(f'<a href="{href(locale,j)}"'+(' aria-current="page"' if j==i else '')+'>'+E(n)+'</a>' for j,n in enumerate(d['nav']))
 langs=''.join(f'<a data-language="{l}" href="{href(l,i)}" lang="{l}"'+(' aria-current="true"' if l==locale else '')+'>'+E(x['label'])+'</a>' for l,x in L.items())
 if i==0:
  content=f'<section class="hero"><div><p class="eyebrow">{E(d["status"])}</p><h1>{E(d["headline"])}</h1><p class="intro">{E(d["intro"])}</p><div class="privacy-promise"><span class="shield" aria-hidden="true">✓</span><div><strong>{E(d["hero_privacy"][0])}</strong><p>{E(d["hero_privacy"][1])}</p></div></div>{website_links(locale,prefix)}<a class="button" href="{href(locale,1)}">{E(d["cta"])}</a></div><figure class="hero-product"><div class="product-stack"><div class="product-panel summary-panel"><div class="panel-label">{E(d["hero_privacy"][2])}</div><div class="product-crop"><img src="{prefix}{image_path(locale,"ios","08-summary")}" alt="{E(d["captions"][0])}" width="1170" height="2532"></div></div><div class="product-panel trend-panel"><div class="panel-label">{E(d["hero_privacy"][3])}</div><div class="product-crop"><img src="{prefix}{image_path(locale,"ios","11-detail")}" alt="{E(d["captions"][1])}" width="1170" height="2532"></div></div></div><figcaption>{E(d["gallerynote"])}</figcaption></figure></section><section><h2>{E(d["feature_title"])}</h2>{cards(d["features"])}</section><section><h2>{E(d["gallery"])}</h2><div class="gallery">'+''.join(f'<figure><img loading="lazy" src="{prefix}{image_path(locale,p,s)}" alt="{E(d["captions"][n])}"><figcaption>{E(d["captions"][n])}</figcaption></figure>' for n,(p,s) in enumerate(IMAGES))+'</div><p class="muted">'+E(d['gallerynote'])+'</p></section>'
 else:
  items=d[['','guide','privacy','faq'][i]]; content=f'<section class="article"><p class="eyebrow">HealthMore</p><h1>{E(d["nav"][i])}</h1>'+('' if i!=2 else '<p class="muted">2026-12-29 · v1.0</p>')+''.join(f'<article><h2>{E(t)}</h2><p>{E(b)}</p></article>' for t,b in items)+'</section>'
 meta=f'<meta property="og:type" content="website"><meta property="og:site_name" content="HealthMore"><meta property="og:title" content="{E(title)}"><meta property="og:description" content="{E(desc)}"><meta property="og:url" content="{canon}"><meta property="og:image" content="{BASE}/{image_path(locale,"ios","08-summary")}"><meta name="twitter:card" content="summary"><meta name="twitter:title" content="{E(title)}"><meta name="twitter:description" content="{E(desc)}"><meta name="twitter:image" content="{BASE}/{image_path(locale,"ios","08-summary")}">'
 structured=json.dumps({'@context':'https://schema.org','@type':'SoftwareApplication','name':STORE_NAMES.get(locale,'HealthMore'),'operatingSystem':'iOS, Android','applicationCategory':'HealthApplication','description':d['intro'],'url':canon},ensure_ascii=False).replace('</','<\\/') if i==0 else ''
 return '<!doctype html>\n<html lang="'+locale+'"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>'+E(title)+'</title><meta name="description" content="'+E(desc)+'"><link rel="canonical" href="'+canon+'">'+alternates+meta+'<link rel="stylesheet" href="'+prefix+'assets/site.css?v=20261229-download"><link rel="icon" href="'+prefix+'assets/favicon-light.png" type="image/png" sizes="64x64"><link rel="icon" href="'+prefix+'assets/favicon-dark.png" type="image/png" sizes="64x64" media="(prefers-color-scheme: dark)"><link rel="apple-touch-icon" href="'+prefix+'assets/icon-light.png">'+(f'<script type="application/ld+json">{structured}</script>' if structured else '')+'</head><body><header><div class="header"><a class="brand" href="'+href(locale,0)+'"><picture class="brand-icon"><source media="(prefers-color-scheme: dark)" srcset="'+prefix+'assets/icon-dark.png"><img src="'+prefix+'assets/icon-light.png" alt="" width="32" height="32"></picture>'+E(name)+'</a><nav>'+nav+'</nav><details class="languages"><summary>'+E(d['label'])+'</summary><div>'+langs+'</div></details></div></header><main>'+content+'<p class="notice">'+E(d['notice'])+'</p></main><footer><div><a href="https://ct106.com">'+E(d['contact'])+'</a><span>© 2026 HealthMore · Tao Chen</span></div><nav>'+nav+'</nav></footer>'+REMEMBER+(JS if root else '')+'</body></html>\n'
for l,d in L.items():
 for i,p in enumerate(PAGES):
  output=SITE/l/p/'index.html';output.parent.mkdir(parents=True,exist_ok=True);output.write_text(page(l,i),encoding='utf-8')
(SITE/'index.html').write_text(page('en',0,root=True),encoding='utf-8')
(SITE/'privacy.html').write_text(page('en',2,alias=True),encoding='utf-8')
# Sitemap maps all published-ready routes, no alias duplicates.
rows=[f'<url><loc>{BASE}/</loc></url>']
for l in L:
 for p in PAGES:
  rows.append(f'<url><loc>{X(BASE+"/"+l+"/"+p)}</loc>'+''.join(f'<xhtml:link rel="alternate" hreflang="{a}" href="{BASE}/{a}/{p}"/>' for a in L)+'</url>')
(SITE/'sitemap.xml').write_text('<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">'+''.join(rows)+'</urlset>')
(SITE/'robots.txt').write_text(f'User-agent: *\nAllow: /\nSitemap: {BASE}/sitemap.xml\n')
print('Generated 26 HTML pages, 24 localized demo screenshots, sitemap and robots.')
