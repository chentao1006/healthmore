#!/usr/bin/env python3
"""Render placement-specific title/search creative artwork from actual local store screenshots."""
from pathlib import Path
import base64, html, struct, subprocess, tempfile, sys, json, hashlib
REPO=Path(__file__).resolve().parents[1]
ICON=REPO/'ios/HealthMore/Assets.xcassets/AppIcon.appiconset/AppIcon-Light.png'
OUT=Path(sys.argv[1]).expanduser().resolve() if len(sys.argv)>1 else REPO/'assets/store/apple'
CHROME='/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
L={
 'zh-Hans':{'feature':('系统健康之外','记录更多','')},
 'zh-Hant':{'feature':('系統健康之外','記錄更多','')},
 'en':{'feature':('Health records','beyond the basics.','')},
 'ja':{'feature':('健康アプリの先へ。','もっと記録。','')},
 'ko':{'feature':('시스템 건강 앱 너머','더 많은 기록','')},
 'de':{'feature':('Mehr Laborwerte.','Mehr Überblick.','')},
 'fr':{'feature':('Plus de données.','Une vue complète.','')},
 'es':{'feature':('Más datos de salud.','Una visión completa.','')},
 'it':{'feature':('Più dati di salute.','Una visione completa.','')},
}
FONT={'zh-Hans':'"PingFang SC"','zh-Hant':'"PingFang TC"','ja':'"Hiragino Sans"','ko':'"Apple SD Gothic Neo"'}
def e(s): return html.escape(s)
def data(p): return 'data:image/png;base64,'+base64.b64encode(Path(p).read_bytes()).decode()
def base(w,h,locale,style,body):
    return f'<!DOCTYPE html><html lang="{locale}"><meta charset="utf-8"><style>*{{box-sizing:border-box}} html,body{{width:{w}px;height:{h}px;margin:0;overflow:hidden;font-family:{FONT.get(locale,"-apple-system")},-apple-system,BlinkMacSystemFont,Arial,sans-serif;}}{style}</style><body>{body}</body></html>'
def render(doc,out,w,h):
    out.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='hm-creative-render-') as tmp:
        p=Path(tmp)/'artwork.html';p.write_text(doc,encoding='utf-8')
        cmd=[CHROME,'--headless','--no-first-run','--no-default-browser-check','--disable-background-networking','--disable-component-update','--disable-sync','--disable-gpu','--disable-extensions','--hide-scrollbars','--force-device-scale-factor=1',f'--user-data-dir={tmp}/profile',f'--window-size={w},{h}',f'--screenshot={out}',p.as_uri()]
        subprocess.run(cmd,check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=45)
    hdr=out.read_bytes()[:26];assert struct.unpack('>II',hdr[16:24])==(w,h) and hdr[24:26]==b'\x08\x02'
# Reuse the original feature graphic's visual language, fonts, colors, crop, and brand.
# Independent Apple header and search-safe templates avoid one overly small universal layout.
# Do not typeset the product name onto promotional artwork: the icon and feature copy survive a rename.
for locale in L:
    l=L[locale].copy()
    a,b,sub=l['feature']
    sub={'zh-Hans':'化验指标 · 趋势 · 隐私','zh-Hant':'檢驗指標 · 趨勢 · 隱私','en':'Lab results · Trends · Privacy','ja':'検査値・推移・プライバシー','ko':'검사 수치 · 추세 · 개인정보','de':'Laborwerte · Verläufe · Privat','fr':'Analyses · Tendances · Confidentialité','es':'Análisis · Tendencias · Privacidad','it':'Analisi · Andamenti · Privacy'}[locale]
    for kind,w,h,sx,sy,sw,sh in [('header',3840,1646,1097,493,1646,661),('search',3840,2560,836,765,2168,1030)]:
        scale=sh/661; box=int(sh*1.45); tw=int(sw*.66); fs=int((165 if locale in ('zh-Hans','zh-Hant','ja','ko') else 108)*scale)
        if locale=='ko': fs=int(115*scale)
        if locale=='ja': fs=int(116*scale)
        if locale in ('de','fr','es','it'):fs=int(102*scale)
        brand=int(78*scale); subfs=int((80 if locale in ('zh-Hans','zh-Hant','ja','ko') else 72)*scale)
        style=f'''
body{{background:linear-gradient(125deg,#fff9f2 10%,#ffe9d2 54%,#ece8ff 100%);color:#222135;}}
.orb{{position:absolute;right:-250px;top:-500px;width:{int(h*1.18)}px;height:{int(h*1.18)}px;border-radius:100%;background:radial-gradient(circle at 45% 48%,#fff8,#ffffff00 68%);border:5px solid #ffffff66}}
.orb2{{position:absolute;right:200px;bottom:-650px;width:{int(h*1.0)}px;height:{int(h*1.0)}px;border-radius:100%;background:radial-gradient(circle,#b2c8ff50,#ffffff00 68%);}}
.ambient{{position:absolute;left:-{int(h*.27)}px;top:{int(h*.12)}px;width:{int(h*.70)}px;height:{int(h*1.25)}px;border:12px solid #ffffff9e;border-radius:{int(h*.087)}px;background:#ffffff45;transform:rotate(-15deg);overflow:hidden;box-shadow:0 35px 100px #8c6a5a15;opacity:.34}}
.ambient img{{width:100%;height:auto;display:block;}}
.aura{{position:absolute;left:-{int(h*.36)}px;bottom:-{int(h*.4)}px;width:{int(h*1.2)}px;height:{int(h*1.2)}px;border:4px solid #fff6;border-radius:100%;background:radial-gradient(circle at 65% 20%,#ffd9b83b,transparent 70%);}}
.safe{{position:absolute;left:{sx}px;top:{sy}px;width:{sw}px;height:{sh}px;display:flex;align-items:center;justify-content:flex-start;gap:45px}}
.r{{position:absolute;left:{int(sw*.69)}px;top:{int((sh-box)/2)}px;width:{box}px;height:{box}px;background:white;border-radius:{int(box*.217)}px;box-shadow:0 {int(box*.081)}px {int(box*.157)}px #654e6328;overflow:hidden;transform:scale(.96)}}
.r img{{position:absolute;width:100%;height:100%;left:0;top:0;display:block;object-fit:contain;}}
.text{{position:relative;z-index:3;flex:0 0 {tw}px;min-width:0;width:{tw}px;}}
.brand{{font-size:{brand}px;font-weight:800;letter-spacing:-.04em;color:#b34b00;margin-bottom:{int(sh*.035)}px;}}
h1{{font-size:{fs}px;line-height:1.12;margin:0;letter-spacing:-.035em;font-weight:800;white-space:nowrap}}
h1 strong{{color:#b34b00}}
.sub{{margin-top:{int(sh*.032)}px;font-size:{subfs}px;font-weight:650;color:#454253;line-height:1.35;white-space:nowrap}}
.line{{height:{int(sh*.008)}px;width:{int(sh*.12)}px;background:#ff9500;border-radius:9px;margin-top:{int(sh*.035)}px;}}
'''
        shot=REPO/'assets/store/raw/ios/iphone-18-pro-max'/locale/'03-trend.png'
        if not shot.exists(): shot=REPO/'assets/store/raw/ios/iphone-air'/locale/'03-trend.png'
        body=f'<div class="orb"></div><div class="orb2"></div><div class="aura"></div><div class="ambient"><img src="{data(shot)}"></div><div class="safe"><div class="text"><h1><span>{e(a)}</span><br><strong>{e(b)}</strong></h1><div class="line"></div><div class="sub">{e(sub)}</div></div><div class="r"><img src="{data(ICON)}"></div></div><script>const t=document.querySelector("h1"),s=document.querySelector(".sub"),b=document.querySelector(".text"); for(let j=0;j<100 && Math.max(...[...t.children].map(c=>c.getBoundingClientRect().width))>b.clientWidth;j++)t.style.fontSize=(parseFloat(getComputedStyle(t).fontSize)-2)+"px";for(let j=0;j<100 && s.scrollWidth>s.clientWidth;j++)s.style.fontSize=(parseFloat(getComputedStyle(s).fontSize)-1)+"px";</script>'
        out=OUT/locale/'submission'/'creative'/f'{kind}-{w}x{h}.png'
        render(base(w,h,locale,style,body),out,w,h)
        print(out,flush=True)
