"""Generate a portable side-by-side review of the simulator captures."""
import base64
from pathlib import Path
import struct

folder = Path(__file__).resolve().parents[1] / 'docs' / 'screenshots'
groups = [
    ('摘要与设置', [(8,'摘要'), (1,'首次使用'), (9,'设置'), (28,'隐藏最近记录'), (24,'取消全部置顶')]),
    ('浏览与搜索', [(13,'浏览指标'), (16,'按缩写查找 LDL'), (17,'没有匹配结果'), (14,'创建指标'), (15,'自定义指标已加入')]),
    ('录入与修改', [(3,'添加数据'), (4,'填写数值'), (10,'切换单位'), (19,'选择日期'), (20,'选择时间'), (21,'无效输入'), (6,'编辑记录'), (7,'删除确认')]),
    ('趋势与历史', [(11,'月趋势'), (12,'周趋势'), (22,'日趋势'), (32,'半年趋势'), (33,'年趋势'), (29,'选择测量点'), (23,'历史记录'), (30,'磅与公斤混合记录'), (2,'暂无数据'), (5,'仅一条记录')]),
    ('导入与导出', [(34,'加密备份'), (35,'导出范围'), (36,'系统保存窗口'), (37,'导入预览'), (38,'导出完成'), (39,'文件选择')]),
    ('深色模式', [(25,'深色摘要'), (27,'深色浏览'), (18,'深色趋势'), (26,'深色录入')]),
]
page = """<!doctype html><html lang="zh-Hans"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>健康+ · 历史界面图册</title>
<style>
*{box-sizing:border-box}body{margin:0;color:#1f2229;background:#f5f5f7;font:16px/1.5 -apple-system,BlinkMacSystemFont,"PingFang SC",sans-serif}
header,main,nav div{width:min(1160px,94%);margin:auto}header{padding:36px 0 20px}h1{font-size:clamp(26px,4vw,40px);margin:0;letter-spacing:-.04em}
small,figcaption,p{color:#61616d}p{margin:8px 0}small{font-size:13px;font-weight:600;letter-spacing:.04em}nav{position:sticky;top:0;z-index:2;background:#fffffff5;border-block:1px solid #e6e6ea}
nav div{display:flex;overflow:auto;gap:26px;padding:14px 0}a{color:#ac1542;text-decoration:none;white-space:nowrap;font-weight:600;font-size:15px}a:hover{text-decoration:underline}
section{scroll-margin-top:70px;margin:28px 0 50px}h2{font-size:22px}h3{margin:0 0 14px;font-size:17px}h3 span{font-variant-numeric:tabular-nums;color:#bd1645;font-size:14px;margin-right:10px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,455px),1fr));gap:20px}
article{background:white;border:1px solid #e6e6ea;border-radius:22px;padding:clamp(12px,2vw,24px);max-width:590px}
.pair{display:flex;gap:4%;align-items:flex-start}figure{margin:0;width:48%}figcaption{font-size:14px;margin-bottom:8px}
img{display:block;width:100%;height:auto}figure img{border-radius:12px;box-shadow:0 0 0 1px #0001;cursor:zoom-in}button{font:inherit;cursor:pointer;border:0;border-radius:25px;padding:8px 15px}
figure button{display:block;padding:0;width:100%;background:none}
dialog{border:0;border-radius:15px;padding:0;max-width:98vw;background:#17181c;color:white;max-height:99dvh}
dialog::backdrop{background:#121319de}dialog img{height:81dvh;width:100%;object-fit:contain}
dialog footer{display:flex;gap:8px;align-items:center;justify-content:center;padding:10px;flex-wrap:wrap;font-size:14px}
dialog button{background:#303138;color:white}dialog img.big{height:auto;width:auto;max-width:none;cursor:zoom-out}dialog img{cursor:zoom-in}
@media(max-width:550px){nav div{gap:18px}article{border-radius:14px}figure img{border-radius:7px}h3{font-size:16px}}
</style><header><small>HEALTHMORE　/　iOS + Android</small><h1>健康+ · 历史界面图册</h1>
<p>38 组历史界面与状态，共 76 张模拟器截图。点击图片放大，按左右键切换。</p>
<small>iPhone 17e · iOS 27.2　 /　Android 15 · 1080 × 2340 竖屏模拟器<br>全部使用测试数据。部分日期、时间和键盘由系统显示。</small></header><nav><div>"""
page += ''.join(f'<a href="#g{i}">{title}</a>' for i,(title,_) in enumerate(groups))+'</div></nav><main>'
seen=set()
for i,(title,entries) in enumerate(groups):
    page += f'<section id="g{i}"><h2>{title}</h2><div class="grid">'
    for index,label in entries:
        page += f'<article><h3><span>{len(seen)+1:02d}</span>{label}</h3><div class="pair">'
        seen.add(index)
        for platform in ['iOS','Android']:
            file, = (folder/platform.lower()).glob(f'{index:02d}-*.png')
            data=file.read_bytes()
            assert data[:8]==b'\x89PNG\r\n\x1a\n' and data[-8:-4]==b'IEND'
            w,h=struct.unpack('>II',data[16:24])
            assert h>w>800
            src=base64.b64encode(data).decode()
            page+=f'<figure><figcaption>{platform}</figcaption><button><img loading="lazy" width="{w}" height="{h}" alt="{platform} · {label}" src="data:image/png;base64,{src}"></button></figure>'
        page+='</div></article>'
    page+='</div></section>'
assert seen==set(range(1,31)) | set(range(32,40))
page+='''</main><dialog><img alt=""><footer><button id="prev">上一张</button><span></span><button id="next">下一张</button><button id="close">关闭</button></footer></dialog>
<script>
const photos=[...document.querySelectorAll("figure img")], dlg=document.querySelector("dialog"), big=dlg.querySelector("img");
let i=0;
function show(n){
 i=(n+photos.length)%photos.length;
 big.className="";big.src=photos[i].src;big.alt=photos[i].alt;
 dlg.querySelector("span").textContent=(i+1)+" / "+photos.length+"　"+big.alt;
 if(!dlg.open)dlg.showModal();
 dlg.scrollTo(0,0)
}
photos.forEach((img,n)=>img.parentElement.onclick=()=>show(n));
big.onclick=()=>big.classList.toggle("big");
document.querySelector("#prev").onclick=()=>show(i-1);
document.querySelector("#next").onclick=()=>show(i+1);
document.querySelector("#close").onclick=()=>dlg.close();
dlg.onkeydown=e=>{if(e.key==="ArrowRight")show(i+1);if(e.key==="ArrowLeft")show(i-1)};
</script></html>'''
(folder/'index.html').write_text(page,encoding='utf-8')
print('Verified 38 screenshot pairs')
