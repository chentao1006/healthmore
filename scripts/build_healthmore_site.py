#!/usr/bin/env python3
from pathlib import Path
from html import escape as E
from xml.sax.saxutils import escape as X
import shutil, os, json, subprocess, struct, hashlib
from website_content import L
from distribution_links import website_links, STORE_NAMES, APK, direct_release
from seo_content import SEO, LAB, SOCIAL
ROOT=Path(__file__).resolve().parent.parent
SITE=ROOT; BASE=os.environ.get('HEALTHMORE_SITE_URL','https://healthmore.ct106.com').rstrip('/')
from blog_content import BLOG, POSTS, PAGES, CORE_PAGES, DOWNLOAD_CTA, metadata
IMAGES=[('ios','08-summary'),('ios','11-detail'),('android','13-browse'),('android','34-backup')]
(SITE/'assets').mkdir(exist_ok=True)
def image_path(locale,plat,img):
 return f'assets/screenshots/{locale}/{plat}-{img}.webp'
def png_path(locale,plat,img):
 return f'assets/screenshots/{locale}/{plat}-{img}.png'
# Use the real native icon, with a content-versioned path for share crawler caches.
ICON_SOURCE=ROOT/'ios/HealthMore/Assets.xcassets/AppIcon.appiconset/AppIcon-Light.png'
SHARE_PATH='assets/social/app-icon-'+hashlib.sha256(ICON_SOURCE.read_bytes()).hexdigest()[:12]+'.png'
SHARE_SIZE=512
def image_size(locale,plat,img):
 with (SITE/png_path(locale,plat,img)).open('rb') as f:
  assert f.read(8)==b'\x89PNG\r\n\x1a\n'; f.read(8);return struct.unpack('>II',f.read(8))
def screenshot(locale,plat,img,prefix,alt,lazy=False):
 w,h=image_size(locale,plat,img)
 return f'<picture><source type="image/webp" srcset="{prefix}{image_path(locale,plat,img)}"><img src="{prefix}{png_path(locale,plat,img)}" alt="{E(alt)}" width="{w}" height="{h}"'+(' loading="lazy" decoding="async"' if lazy else ' fetchpriority="high" decoding="async"')+'></picture>'
# Each language uses actual matching native captures, including the root's English fallback.
for locale in L:
 for plat,img in IMAGES:
  source=ROOT/'docs/website-screenshots'/locale/plat/(img+'.png')
  target=SITE/png_path(locale,plat,img)
  target.parent.mkdir(parents=True,exist_ok=True)
  updated=not target.exists() or source.read_bytes()!=target.read_bytes()
  if updated:shutil.copy2(source,target)
  # Lossless WebP retains the original screenshot text and geometry. Keep PNG fallback.
  webp=SITE/image_path(locale,plat,img)
  if updated or not webp.exists():subprocess.run(['cwebp','-quiet','-lossless','-z','3',str(target),'-o',str(webp)],check=True)

# Keep legacy JPG URLs available to existing shares but stop using cropped screenshots.
share=SITE/SHARE_PATH;share.parent.mkdir(parents=True,exist_ok=True)
subprocess.run(['sips','--resampleHeightWidth',str(SHARE_SIZE),str(SHARE_SIZE),str(ICON_SOURCE),'--out',str(share)],check=True,stdout=subprocess.DEVNULL)

# Preserve older direct image URLs for cached website/OG cards; the current pages never use these aliases.
for plat,img in IMAGES:
 shutil.copy2(SITE/png_path('zh-Hans',plat,img),SITE/'assets'/f'{plat}-{img}.png')
for name in ('icon-light.png','icon-dark.png','favicon-light.png','favicon-dark.png'):
 shutil.copy2(ROOT/'docs/branding'/name,SITE/'assets'/name)
# Root selects first supported browser language; explicit locale pages never redirect.
JS='''<script>(()=>{const supported=['zh-Hans','zh-Hant','en','ja','ko','de','fr','es','it'];const url=new URL(location.href);const map=value=>{if(!value)return '';const s=value.toLowerCase().replace(/_/g,'-');const parts=s.split('-');if(parts[0]==='zh'){if(parts.includes('hans'))return 'zh-Hans';return parts.includes('hant')||parts.some(x=>['tw','hk','mo'].includes(x))?'zh-Hant':'zh-Hans'}return supported.find(x=>x.toLowerCase()===parts[0])||''};const explicit=map(url.searchParams.get('lang'));let manual='';try{manual=map(localStorage.getItem('healthmore-manual-language-v2'))}catch(e){}const system=[...(navigator.languages||[]),navigator.language].map(map).find(Boolean);const lang=explicit||manual||system||'en';if(explicit)url.searchParams.delete('lang');location.replace('./'+lang+'/'+url.search+url.hash)})()</script>'''
WEB_ANALYTICS='''<!-- Cloudflare Web Analytics --><script type='module' src='https://static.cloudflareinsights.com/beacon.min.js' data-cf-beacon='{"token": "b5dd93110d1040ba8a8855440dcf1df1"}'></script><!-- End Cloudflare Web Analytics -->'''
REMEMBER='''<script>(()=>{const menu=document.querySelector('details.languages');if(!menu)return;const trigger=menu.querySelector('summary');const dismiss=e=>{if(menu.open&&!menu.contains(e.target))menu.open=false};document.addEventListener('pointerdown',dismiss,true);document.addEventListener('click',dismiss);document.addEventListener('keydown',e=>{if(e.key==='Escape'&&menu.open){menu.open=false;trigger.focus()}});window.addEventListener('pageshow',()=>{menu.open=false});menu.querySelectorAll('[data-language]').forEach(a=>a.addEventListener('click',()=>{try{localStorage.setItem('healthmore-manual-language-v2',a.dataset.language)}catch(e){}menu.open=false}))})()</script>'''
GLOBE='<svg class="language-globe" aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9.5"/><ellipse cx="12" cy="12" rx="4.5" ry="9.5"/><path d="M2.5 12h19"/></svg>'
def cards(items, cls='cards'):
 return '<div class="'+cls+'">'+''.join(f'<article><h3>{E(t)}</h3><p>{E(b)}</p></article>' for t,b in items)+'</div>'
def page(locale,i,root=False,alias=False):
 d=L[locale]; name=d['name']; is_blog=i>=len(CORE_PAGES); path=PAGES[i]; suffix,desc,heading=metadata(locale,path) if is_blog else SEO[locale][i]; title=name+' | '+suffix; prefix='' if root or alias else '../'*(1+path.count('/'))
 href=lambda lang,j: prefix+lang+'/'+PAGES[j]
 canon=BASE+'/' if root else BASE+'/'+locale+'/'+PAGES[i]
 alternates=''.join(f'<link rel="alternate" hreflang="{x}" href="{BASE}/{x}/{PAGES[i]}">' for x in L)+f'<link rel="alternate" hreflang="x-default" href="{BASE}/{"" if i==0 else "en/"+PAGES[i]}">'
 nav=''.join(f'<a href="{href(locale,j)}"'+(' aria-current="page"' if j==i else '')+'>'+E(n)+'</a>' for j,n in enumerate(d['nav']))
 nav+=f'<a href="{href(locale,len(CORE_PAGES))}"'+(' aria-current="page"' if is_blog else '')+'>'+E(BLOG[locale][0])+'</a>'
 langs=''.join(f'<a data-language="{l}" href="{href(l,i)}" lang="{l}"'+(' aria-current="true"' if l==locale else '')+'>'+E(x['label'])+'</a>' for l,x in L.items())
 if i==0:
  content=f'<section class="hero"><div><p class="eyebrow">{E(d["status"])}</p><h1>{E(heading)}</h1><p class="intro">{E(d["intro"])}</p><div class="privacy-promise"><span class="shield" aria-hidden="true">✓</span><div><strong>{E(d["hero_privacy"][0])}</strong><p>{E(d["hero_privacy"][1])}</p></div></div>{website_links(locale,prefix)}<a class="button" href="{href(locale,1)}">{E(d["cta"])}</a></div><figure class="hero-product"><div class="product-stack"><div class="product-panel summary-panel"><div class="panel-label">{E(d["hero_privacy"][2])}</div><div class="product-crop">{screenshot(locale,"ios","08-summary",prefix,LAB[locale]["alt"][0])}</div></div><div class="product-panel trend-panel"><div class="panel-label">{E(d["hero_privacy"][3])}</div><div class="product-crop">{screenshot(locale,"ios","11-detail",prefix,LAB[locale]["alt"][1])}</div></div></div><figcaption>{E(d["gallerynote"])}</figcaption></figure></section><section><h2>{E(d["feature_title"])}</h2>{cards(d["features"])}<p class="context-link"><a href="{href(locale,4)}">{E(LAB[locale]["link"])} →</a></p></section><section><h2>{E(d["gallery"])}</h2><div class="gallery">'+''.join(f'<figure>{screenshot(locale,p,s,prefix,LAB[locale]["alt"][n],lazy=True)}<figcaption>{E(d["captions"][n])}</figcaption></figure>' for n,(p,s) in enumerate(IMAGES))+'</div><p class="muted">'+E(d['gallerynote'])+'</p></section>'
 elif is_blog:
  label,blog_heading,blog_intro,read,back=BLOG[locale]
  if path=='blog/':
   content=f'<section class="blog-list"><h1>{E(label)}</h1><p class="blog-list-intro">{E(blog_intro)}</p><div class="blog-cards">'
   for slug,post in sorted(POSTS.items(),key=lambda item:item[1]['date'],reverse=True):
    t,_,_=post['locales'][locale]; excerpt=post['abstracts'][locale]; link=href(locale,PAGES.index(f'blog/{slug}/'))
    content+=f'<article class="blog-card"><time class="blog-date" datetime="{post["date"]}">{post["date"]}</time><h2><a href="{link}">{E(t)}</a></h2><p class="blog-excerpt">{E(excerpt)}</p><p class="blog-read"><a href="{link}">{E(read)} →</a></p></article>'
   content+='</div></section>'
  else:
   post=POSTS[path.split('/')[1]];t,lead,items=post['locales'][locale]
   content=f'<section class="blog-post"><p class="blog-breadcrumb"><a href="{href(locale,len(CORE_PAGES))}">{E(label)}</a></p><time class="blog-date" datetime="{post["date"]}">{post["date"]}</time><h1>{E(t)}</h1><p class="blog-lead">{E(lead)}</p>'+''.join(f'<article><h2>{E(t)}</h2><p>{E(b)}</p></article>' for t,b in items)+f'<p class="blog-read"><a href="{href(locale,1)}">{E(d["nav"][1])} →</a> · <a href="{href(locale,len(CORE_PAGES))}">{E(back)}</a></p><div class="blog-download" id="download">{website_links(locale,prefix,DOWNLOAD_CTA[locale])}</div></section>'
 elif i==4:
  lab=LAB[locale]
  content=f'<section class="article"><p class="eyebrow">{E(name)}</p><h1>{E(heading)}</h1><p class="intro">{E(lab["lead"])}</p>'+''.join(f'<article><h2>{E(t)}</h2><p>{E(b)}</p></article>' for t,b in lab['sections'])+f'<div class="gallery lab-gallery"><figure>{screenshot(locale,"ios","08-summary",prefix,lab["alt"][0],lazy=True)}<figcaption>{E(d["captions"][0])}</figcaption></figure><figure>{screenshot(locale,"ios","11-detail",prefix,lab["alt"][1],lazy=True)}<figcaption>{E(d["captions"][1])}</figcaption></figure></div><p class="muted">{E(d["gallerynote"])}</p><p class="context-link"><a href="{href(locale,1)}">{E(SEO[locale][1][2])} →</a> · <a href="{href(locale,0)}">{E(name)}</a> · <a href="{href(locale,2)}">{E(d["nav"][2])}</a></p></section>'
 else:
  items=d[['','guide','privacy','faq'][i]]; content=f'<section class="article"><p class="eyebrow">{E(name)}</p><h1>{E(heading)}</h1>'+('' if i!=2 else '<p class="muted">2026-12-29 · v1.0</p>')+''.join(f'<article><h2>{E(t)}</h2><p>{E(b)}</p></article>' for t,b in items)
  if i in (1,3):content+=f'<p class="context-link"><a href="{href(locale,4)}">{E(LAB[locale]["link"])} →</a></p>'
  content+='</section>'
 share_url=BASE+'/'+SHARE_PATH; home_title,icon_label,summaries=SOCIAL[locale]; image_alt=name+' '+icon_label
 share_title=home_title if i==0 else name+' - '+(d['nav'][i] if i<4 else heading)
 share_desc=desc if is_blog else summaries[i]
 og_locale={'zh-Hans':'zh_CN','zh-Hant':'zh_TW','en':'en_US','ja':'ja_JP','ko':'ko_KR','de':'de_DE','fr':'fr_FR','es':'es_ES','it':'it_IT'}
 meta=f'<meta name="robots" content="index,follow,max-image-preview:large"><meta property="og:type" content="{"website" if i==0 or path=="blog/" else "article"}"><meta property="og:site_name" content="HealthMore"><meta property="og:locale" content="{og_locale[locale]}">'+''.join(f'<meta property="og:locale:alternate" content="{og_locale[l]}">' for l in L if l!=locale)+f'<meta property="og:title" content="{E(share_title)}"><meta property="og:description" content="{E(share_desc)}"><meta property="og:url" content="{canon}"><meta property="og:image" content="{share_url}"><meta property="og:image:secure_url" content="{share_url}"><meta property="og:image:type" content="image/png"><meta property="og:image:width" content="{SHARE_SIZE}"><meta property="og:image:height" content="{SHARE_SIZE}"><meta property="og:image:alt" content="{E(image_alt)}"><meta name="twitter:card" content="summary"><meta name="twitter:title" content="{E(share_title)}"><meta name="twitter:description" content="{E(share_desc)}"><meta name="twitter:image" content="{share_url}"><meta name="twitter:image:alt" content="{E(image_alt)}"><link rel="image_src" href="{share_url}">'
 if is_blog and path!='blog/':
  post=POSTS[path.split('/')[1]]
  meta+=f'<meta property="article:published_time" content="{post["date"]}">'
 website={'@type':'WebSite','@id':BASE+'/#website','name':'HealthMore','alternateName':'衡记','url':BASE+'/'}
 webpage={'@type':'WebPage','@id':canon+'#webpage','url':canon,'name':title,'description':desc,'inLanguage':locale,'isPartOf':{'@id':website['@id']},'primaryImageOfPage':{'@type':'ImageObject','url':share_url,'width':SHARE_SIZE,'height':SHARE_SIZE,'caption':image_alt}}
 graph=[website,webpage]
 if is_blog and path=='blog/':
  webpage['@type']=['WebPage','CollectionPage']
 if i==0:
  app={'@type':['SoftwareApplication','MobileApplication'],'@id':BASE+'/#app','name':STORE_NAMES.get(locale,'HealthMore'),'alternateName':'HealthMore' if locale.startswith('zh') else '衡记','operatingSystem':['iOS 17 or later','iPadOS 17 or later','Android 10 or later'],'applicationCategory':'HealthApplication','description':desc,'url':canon,'image':share_url,'screenshot':[BASE+'/'+image_path(locale,p,img) for p,img in IMAGES],'inLanguage':list(L),'isAccessibleForFree':True,'featureList':[t for t,_ in d['features']]}
  if direct_release():app.update({'offers':{'@type':'Offer','price':'0','priceCurrency':'USD','url':APK},'downloadUrl':APK})
  webpage['mainEntity']={'@id':app['@id']};graph.append(app)
 else:
  crumb_items=[{'@type':'ListItem','position':1,'name':name,'item':BASE+'/'+locale+'/'}]
  if is_blog:
   crumb_items.append({'@type':'ListItem','position':2,'name':BLOG[locale][0],'item':BASE+'/'+locale+'/blog/'})
   if path!='blog/':crumb_items.append({'@type':'ListItem','position':3,'name':heading,'item':canon})
  else:crumb_items.append({'@type':'ListItem','position':2,'name':heading,'item':canon})
  crumb={'@type':'BreadcrumbList','@id':canon+'#breadcrumb','itemListElement':crumb_items}
  webpage['breadcrumb']={'@id':crumb['@id']};graph.append(crumb)
 if is_blog:
  blog_url=BASE+'/'+locale+'/blog/'
  # The official product blog is the documented editorial source; no unsupported
  # attribution to an individual writer or medical practitioner.
  editorial={'@type':'Organization','@id':BASE+'/#publisher','name':name,'url':BASE+'/','logo':{'@type':'ImageObject','url':share_url,'width':SHARE_SIZE,'height':SHARE_SIZE}}
  graph.append(editorial)
  if path=='blog/':
   blog={'@type':'Blog','@id':blog_url+'#blog','name':name+' '+BLOG[locale][0],'url':blog_url,'description':desc,'inLanguage':locale,'publisher':{'@id':editorial['@id']},'blogPost':[{'@id':blog_url+slug+'/#article','url':blog_url+slug+'/'} for slug,post in sorted(POSTS.items(),key=lambda item:item[1]['date'],reverse=True)]}
   webpage['mainEntity']={'@id':blog['@id']};graph.append(blog)
  else:
   post=POSTS[path.split('/')[1]]
   article={'@type':'BlogPosting','@id':canon+'#article','headline':heading,'description':desc,'datePublished':post['date'],'inLanguage':locale,'url':canon,'mainEntityOfPage':{'@id':webpage['@id']},'isPartOf':{'@type':'Blog','@id':blog_url+'#blog','url':blog_url,'name':name+' '+BLOG[locale][0]},'author':{'@type':'Organization','@id':editorial['@id'],'name':name,'url':BASE+'/'},'publisher':{'@id':editorial['@id']},'image':{'@type':'ImageObject','url':share_url,'width':SHARE_SIZE,'height':SHARE_SIZE}}
   webpage['mainEntity']={'@id':article['@id']};graph.append(article)
 structured=json.dumps({'@context':'https://schema.org','@graph':graph},ensure_ascii=False).replace('</','<\\/')
 return '<!doctype html>\n<html lang="'+locale+'"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>'+E(title)+'</title><meta name="description" content="'+E(desc)+'"><link rel="canonical" href="'+canon+'">'+alternates+meta+'<link rel="stylesheet" href="'+prefix+'assets/site.css?v='+('20270101-blog-v2' if is_blog else '20261231-language')+'"><link rel="icon" href="'+prefix+'assets/favicon-light.png" type="image/png" sizes="64x64"><link rel="icon" href="'+prefix+'assets/favicon-dark.png" type="image/png" sizes="64x64" media="(prefers-color-scheme: dark)"><link rel="apple-touch-icon" href="'+prefix+'assets/icon-light.png">'+(f'<script type="application/ld+json">{structured}</script>' if structured else '')+'</head><body><header><div class="header"><a class="brand" href="'+href(locale,0)+'"><picture class="brand-icon"><source media="(prefers-color-scheme: dark)" srcset="'+prefix+'assets/icon-dark.png"><img src="'+prefix+'assets/icon-light.png" alt="" width="32" height="32"></picture>'+E(name)+'</a><nav>'+nav+'</nav><details class="languages"><summary>'+GLOBE+'<span>'+E(d['label'])+'</span></summary><div>'+langs+'</div></details></div></header><main'+(' class="blog-main"' if is_blog else '')+'>'+content+'<p class="notice">'+E(d['notice'])+'</p></main><footer><div><a href="https://ct106.com">'+E(d['contact'])+'</a><span>© 2026 HealthMore · Tao Chen</span></div><nav>'+nav+'</nav></footer>'+REMEMBER+(JS if root else '')+WEB_ANALYTICS+'</body></html>\n'
for l,d in L.items():
 for i,p in enumerate(PAGES):
  output=SITE/l/p/'index.html';output.parent.mkdir(parents=True,exist_ok=True);output.write_text(page(l,i),encoding='utf-8')
(SITE/'index.html').write_text(page('en',0,root=True),encoding='utf-8')
(SITE/'privacy.html').write_text(page('en',2,alias=True),encoding='utf-8')
# Sitemap lists each canonical with identical self/reciprocal alternate sets.
def sitemap_alternates(path):
 return ''.join(f'<xhtml:link rel="alternate" hreflang="{l}" href="{BASE}/{l}/{path}"/>' for l in L)+f'<xhtml:link rel="alternate" hreflang="x-default" href="{BASE}/{"" if not path else "en/"+path}"/>'
def sitemap_images(locales):
 return ''.join(f'<image:image><image:loc>{BASE}/{image_path(l,p,img)}</image:loc></image:image>' for l in locales for p,img in IMAGES)
rows=[f'<url><loc>{BASE}/</loc>'+sitemap_alternates('')+sitemap_images(['en'])+'</url>']
for l in L:
 for path in PAGES:
  images=sitemap_images([l]) if not path else (''.join(f'<image:image><image:loc>{BASE}/{image_path(l,"ios",img)}</image:loc></image:image>' for img in ['08-summary','11-detail']) if path=='lab-results/' else '')
  lastmod=(max(post['date'] for post in POSTS.values()) if path=='blog/' else POSTS[path.split('/')[1]]['date']) if path.startswith('blog/') else None
  rows.append(f'<url><loc>{X(BASE+"/"+l+"/"+path)}</loc>'+('<lastmod>'+lastmod+'</lastmod>' if lastmod else '')+sitemap_alternates(path)+images+'</url>')
(SITE/'sitemap.xml').write_text('<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:image="http://www.google.com/schemas/sitemap-image/1.1">'+''.join(rows)+'</urlset>')
(SITE/'robots.txt').write_text(f'User-agent: *\nAllow: /\nDisallow: /ios/\nDisallow: /android/\nDisallow: /shared/\nDisallow: /scripts/\nDisallow: /docs/\nSitemap: {BASE}/sitemap.xml\n')
print(f'Generated {2+len(L)*len(PAGES)} HTML pages, {len(L)*len(IMAGES)} localized WebP/PNG screenshots, one actual native icon for share cards, sitemap and robots.')
