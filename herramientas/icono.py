# SPDX-License-Identifier: AGPL-3.0-or-later
"""Dibuja el icono en SVG (A = completo; delante, detras y mono = icono adaptable de Android) y de ahí saca juego/icono.png y juego/icono_app.
Uso: python icono.py [carpeta]   (con carpeta, deja ahí los SVG y los PNG y no toca el juego)
Los PNG los pinta Chromium: hace falta Node con Playwright (npm install -g playwright && npx playwright install chromium)."""
import os, subprocess, sys, tempfile
JUEGO=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),'juego')
SUELTO=sys.argv[1] if len(sys.argv)>1 else None
SVG=SUELTO or tempfile.mkdtemp()
os.makedirs(SVG,exist_ok=True)
def guarda(n,t):
    with open(os.path.join(SVG,n+'.svg'),'w') as f: f.write(t)
DEF='''<defs>
<linearGradient id="dia" x1="0" y1="0" x2=".6" y2="1"><stop offset="0" stop-color="#FFD23F"/><stop offset=".55" stop-color="#FF8A3D"/><stop offset="1" stop-color="#FF4F79"/></linearGradient>
<linearGradient id="noc" x1="1" y1="0" x2=".3" y2="1"><stop offset="0" stop-color="#6A2BFF"/><stop offset=".5" stop-color="#3512A8"/><stop offset="1" stop-color="#150638"/></linearGradient>
<linearGradient id="gorra" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3D6BFF"/><stop offset="1" stop-color="#1F3FE0"/></linearGradient>
<linearGradient id="capu" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2B1566"/><stop offset="1" stop-color="#170A3D"/></linearGradient>
<linearGradient id="neon" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FF3D8B"/><stop offset="1" stop-color="#FF2E4C"/></linearGradient>
<filter id="glow" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="20" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
<clipPath id="iz"><rect x="-600" y="-600" width="1112" height="2300"/></clipPath><clipPath id="de"><rect x="512" y="-600" width="1200" height="2300"/></clipPath></defs>'''
FONDO='<rect x="-600" y="-600" width="1112" height="2300" fill="url(#%s)"/><rect x="512" y="-600" width="1200" height="2300" fill="url(#%s)"/>'
def fondo(): return '<rect width="512" height="1024" fill="url(#dia)"/><rect x="512" width="512" height="1024" fill="url(#noc)"/>'
def estrella(cx,cy,R,r,n=5):
    import math
    return ' '.join('%.1f,%.1f'%(cx+(R if k%2==0 else r)*math.sin(math.pi*k/n),cy-(R if k%2==0 else r)*math.cos(math.pi*k/n)) for k in range(2*n))
# A: una cara, dos vidas
A='''<g clip-path="url(#iz)">
<path d="M150 1700 V1030 C160 850 300 800 512 800 V1700Z" fill="#1F3FE0"/><path d="M400 806 L512 905 L512 790Z" fill="#DCE6FF"/>
<rect x="430" y="700" width="160" height="150" rx="40" fill="#E8A078"/>
<ellipse cx="262" cy="560" rx="44" ry="58" fill="#F2B48C"/>
<path d="M270 420 L270 590 C270 730 380 810 512 810 L512 420Z" fill="#FFCFA6"/>
<path d="M330 512 L448 524" fill="none" stroke="#3A1D12" stroke-width="26" stroke-linecap="round"/>
<path d="M352 560 L436 568 C434 612 416 632 392 630 C366 628 350 602 352 560Z" fill="#1B1230"/><circle cx="410" cy="586" r="10" fill="#fff"/>
<path d="M446 722 Q478 738 520 738" fill="none" stroke="#1B1230" stroke-width="24" stroke-linecap="round"/>
<path d="M196 330 C170 190 330 130 512 130 L512 430 L262 430 C240 400 205 380 196 330Z" fill="url(#gorra)"/>
<path d="M258 380 L512 380 L512 446 L262 446Z" fill="#12225F"/>
<path d="M222 470 C250 428 380 424 512 424 L512 486 C400 478 300 490 236 506 C214 510 208 490 222 470Z" fill="#0C1740"/></g>
<g clip-path="url(#de)">
<path d="M874 1700 V1030 C864 850 740 800 512 800 V1700Z" fill="#221052"/>
<path d="M512 112 C760 130 846 330 832 590 C824 760 730 880 512 886Z" fill="url(#capu)"/>
<path d="M512 112 C760 130 846 330 832 590 C824 760 730 880 512 886" fill="none" stroke="#9A5BFF" stroke-width="20"/>
<path d="M512 262 C690 262 752 420 744 570 C736 720 650 800 512 806Z" fill="#0A0420"/>
<path d="M586 566 L694 512 C704 590 636 622 592 604 C578 598 576 578 586 566Z" fill="url(#neon)" filter="url(#glow)"/>
<path d="M504 738 Q574 738 622 672" fill="none" stroke="#FF3D8B" stroke-width="22" stroke-linecap="round"/>
<path d="M600 872 L606 985" stroke="#9A5BFF" stroke-width="18" stroke-linecap="round"/></g>
<polygon points="%s" fill="#FFD23F" stroke="#FFD23F" stroke-width="22" stroke-linejoin="round" clip-path="url(#iz)"/><polygon points="%s" fill="#FF3D8B" stroke="#FF3D8B" stroke-width="22" stroke-linejoin="round" clip-path="url(#de)"/>
'''%(estrella(512,275,72,33),estrella(512,275,72,33))
# B: placa con sol y luna
esc='M512 120 C620 200 730 214 826 212 C852 520 760 780 512 912 C264 780 172 520 198 212 C294 214 404 200 512 120Z'
B='''<path d="%s" fill="#fff" stroke="#fff" stroke-width="44" stroke-linejoin="round"/>
<path d="%s" fill="url(#gorra)" clip-path="url(#iz)"/><path d="%s" fill="#12062F" clip-path="url(#de)"/>
<g clip-path="url(#iz)" stroke="#FFD23F" stroke-width="40" stroke-linecap="round"><circle cx="512" cy="480" r="128" fill="#FFD23F" stroke="none"/><path d="M512 250V300M350 318L386 354M282 480H332M350 642L386 606M512 710V660"/></g>
<g clip-path="url(#de)"><circle cx="512" cy="480" r="196" fill="url(#neon)" filter="url(#glow)"/><circle cx="582" cy="436" r="150" fill="#12062F"/></g>
'''%(esc,esc,esc)
# C: monograma D/T con rotación de turno
C='''<g stroke-linecap="round" stroke-linejoin="round" fill="none">
<path d="M330 250 H500 C690 250 790 370 790 512 C790 654 690 774 500 774 H330 Z" stroke="#fff" stroke-width="118" clip-path="url(#iz)"/>
<path d="M330 250 H500 C690 250 790 370 790 512 C790 654 690 774 500 774 H330 Z" stroke="url(#neon)" stroke-width="118" clip-path="url(#de)" filter="url(#glow)"/></g>
<circle cx="512" cy="512" r="88" fill="#FFD23F" clip-path="url(#iz)"/><g clip-path="url(#de)"><circle cx="512" cy="512" r="88" fill="#fff"/></g>'''
def svg(c,f=True,k=1.0,w=1024): 
    t='translate(%f %f) scale(%f)'%(512*(1-k),512*(1-k),k)
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="%d" height="%d">%s%s<g transform="%s">%s</g></svg>'%(w,w,DEF,fondo() if f else '',t,c)
Z='<g transform="translate(-61 -76) scale(1.12)">%s</g>'%A
guarda('A',svg(Z)); guarda('delante',svg(Z,False,2/3))
guarda('detras','<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">%s%s</svg>'%(DEF,fondo()))
# de un solo color, para los iconos con el tema del móvil
M='''<g fill="#fff"><path clip-path="url(#iz)" fill-rule="evenodd" d="M196 330C170 190 330 130 500 130V424C380 424 250 428 222 470C208 490 214 510 236 506L270 500V590C270 730 380 810 500 810V738Q478 738 446 722L460 700Q480 712 500 712V486C400 478 340 484 290 494V470H500V424ZM352 560L436 568C434 612 416 632 392 630C366 628 350 602 352 560Z"/>
<path clip-path="url(#de)" d="M524 112C760 130 846 330 832 590C824 760 730 880 524 886V806C650 800 736 720 744 570C752 420 690 262 524 262Z"/><path d="M586 566L694 512C704 590 636 622 592 604C578 598 576 578 586 566Z"/><path d="M150 1700V1030C160 870 290 830 500 826V1700ZM524 910V1700H874V1030C870 940 820 890 760 870Q660 910 524 910Z"/></g>'''
guarda('mono',svg('<g transform="translate(-61 -76) scale(1.12)">%s</g>'%M,False,2/3))
PNG=[('A',512,'icono.png'),('A',192,'icono_app/192.png'),('delante',432,'icono_app/delante.png'),('detras',432,'icono_app/detras.png'),('mono',432,'icono_app/mono.png')]
JS='''const {chromium}=require('playwright'),fs=require('fs');(async()=>{const b=await chromium.launch();
for(const [svg,w,png] of JSON.parse(process.argv[1])){const p=await b.newPage({viewport:{width:w,height:w}});
await p.setContent(`<body style="margin:0;background:transparent"><img src="data:image/svg+xml;base64,${fs.readFileSync(svg).toString('base64')}" style="width:${w}px;display:block">`);
await p.screenshot({path:png,omitBackground:true});await p.close()}
await b.close()})().catch(e=>{console.error(e.message);process.exit(1)})'''
import json
destino=SUELTO or JUEGO
os.makedirs(os.path.join(destino,'icono_app'),exist_ok=True)
globales=subprocess.run(['npm','root','-g'],capture_output=True,text=True).stdout.strip()
subprocess.run(['node','-e',JS,json.dumps([(os.path.join(SVG,a+'.svg'),w,os.path.join(destino,p)) for a,w,p in PNG])],check=True,env={**os.environ,'NODE_PATH':globales})
