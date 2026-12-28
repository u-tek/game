import horn, math, sys
F='fonts/node_modules/@fontsource-variable/mona-sans/files/mona-sans-latin-standard-normal.woff2'
nm,w=horn.svg('NOCTAIRE',30); K=648/w; lx=36; ly=180
logo,lw=horn.svg('HALO & HORN',34)
# the window: 536x800 at (24,352)
WX,WY,WW,WH=24,344,536,800
DX,DY,DR=604,404,64            # the idle chest's dial
LR=112                         # the halo lobe of the upper plate round it
def plateA():
    a=math.radians(152); hx,hy=DX+LR*math.cos(a),DY+LR*math.sin(a)          # where the horn meets the halo
    return f'M24 92H696V{DY+30} A{LR} {LR} 0 0 1 {hx+0:.1f} {hy:.1f} C{hx-.469*82:.1f} {hy-.883*82:.1f} {hx-96:.1f} 332 {hx-214:.1f} 332 L24 332Z'
A=plateA()
B='M24 344H480 L696 452 V1336 H24Z'
def P(d,k,x,y,c,extra=''): return f'<path transform="translate({x} {y}) scale({k:.5f})" d="{d}" fill="{c}" fill-rule="evenodd" {extra}/>'
# her stars: a ring over each letter, filled when she has it
n=6; stars=''.join(f'<circle cx="{44+i*(632/5):.1f}" cy="160" r="5" fill="{"#0a0a0d" if i<5 else "none"}" stroke="#0a0a0d" stroke-width="1.4"/>' for i in range(n))
c=2*math.pi*(DR-9)
dial=f'''<circle cx="{DX}" cy="{DY}" r="{DR+7}" fill="#050507"/><circle cx="{DX}" cy="{DY}" r="{DR+7}" fill="none" stroke="url(#rimd)" stroke-width="1.2"/><circle cx="{DX}" cy="{DY}" r="{DR-9}" fill="#0d0d11"/>
<circle cx="{DX}" cy="{DY}" r="{DR-9}" fill="none" stroke="#24232b" stroke-width="3"/><circle cx="{DX}" cy="{DY}" r="{DR-9}" fill="none" stroke="#ff3b4e" stroke-width="3" stroke-dasharray="{c*.41:.1f} {c:.1f}" transform="rotate(-90 {DX} {DY})" filter="url(#glow)"/>'''
rows=[('War',1,'Drezza is up'),('District',0,'Building'),('Spire',0,'Floor 12'),('Rival',1,'Rue waits'),('Bag',0,'38 items')]
ry=556; step=80
menu=''.join(f'<div class="row" style="top:{ry+i*step}px">{t}{"<i></i>" if on else ""}<u>{sub}</u></div>' for i,(t,on,sub) in enumerate(rows))
nav='<div class=nav>'+''.join(f'<span class="{"on" if i==1 else ""}">{t}</span>' for i,t in enumerate(('Heroes','Lobby','Shop','Summon')))+'</div>'
LX,LY,LW,LH=212,968,472,236
FX,FY,FR=LX+LH/2,LY+LH/2,LH/2-22
lens=f'M{LX+LH/2} {LY}H{LX+LW-14}a14 14 0 0 1 14 14V{LY+LH-14}a14 14 0 0 1 -14 14H{LX+LH/2}A{LH/2} {LH/2} 0 0 1 {LX+LH/2} {LY}Z'
html=f'''<!doctype html><meta charset=utf8><style>
@font-face{{font-family:M;src:url({F});font-weight:200 900;font-stretch:75% 125%}}
*{{margin:0;padding:0;box-sizing:border-box}}body{{width:720px;height:1560px;background:#040405;position:relative;overflow:hidden;font-family:M;font-stretch:125%;color:#0a0a0d;font-feature-settings:"tnum","ss01"}}
body>*{{position:absolute}} svg{{left:0;top:0}} .t{{white-space:nowrap}}
.win{{left:{WX}px;top:{WY}px;width:{WW}px;height:{WH}px;background:url(win.png) 0 0/{WW}px auto}}
.her{{left:{WX-100}px;top:{WY-150}px;width:736px;height:950px;background:url(her.png) 0 0/736px 950px}}
.row{{left:572px;width:112px;font-size:18.5px;font-weight:640;letter-spacing:-.25px;height:24px}} .row i{{position:absolute;right:-1px;top:7px;width:9px;height:9px;border-radius:9px;background:radial-gradient(#ffd6d0,#ff4a4e 45%,#e01c30);box-shadow:0 0 13px 4px rgba(255,50,60,.55)}}
.row u{{position:absolute;left:0;top:23px;font-size:13.5px;font-weight:520;letter-spacing:-.1px;text-decoration:none;color:rgba(12,11,16,.62);white-space:nowrap}}
.nav span{{position:relative}} .nav .on{{color:#f4f2f9}} .nav .on:after{{content:'';position:absolute;left:50%;top:-22px;margin-left:-4px;width:8px;height:8px;border-radius:9px;background:radial-gradient(#ffd6d0,#ff4a4e 45%,#e01c30);box-shadow:0 0 13px 4px rgba(255,50,60,.55)}}
.nav{{left:36px;width:648px;display:flex;justify-content:space-between;top:1412px;font-size:21px;font-weight:600;letter-spacing:-.3px;color:#77757f}} 
.lens{{left:0;top:0;width:720px;height:1560px;clip-path:path("{lens}");backdrop-filter:blur(15px) url(#ripple) saturate(1.35) brightness(1.18)}}
.lens:after{{content:"";position:absolute;left:{LX}px;top:{LY}px;width:{LW}px;height:{LH}px;background:linear-gradient(97deg,rgba(255,220,235,.14),rgba(190,184,206,.16) 45%,rgba(236,232,245,.30))}}
</style>
<svg width=720 height=1560 viewBox="0 0 720 1560"><defs>
<radialGradient id=pa gradientUnits=userSpaceOnUse cx=150 cy=80 r=760><stop offset=0 stop-color="#c3c0cd"/><stop offset=.45 stop-color="#9d9aaa"/><stop offset=1 stop-color="#6d6a7a"/></radialGradient>
<radialGradient id=pb gradientUnits=userSpaceOnUse cx=690 cy=640 r=1000><stop offset=0 stop-color="#a9a6b5"/><stop offset=.4 stop-color="#82808f"/><stop offset=1 stop-color="#383742"/></radialGradient>
<linearGradient id=rima x1=0 y1=0 x2=.6 y2=1><stop offset=0 stop-color="#fff"/><stop offset=.6 stop-color="#d9d6e4" stop-opacity=.7 /><stop offset=1 stop-color="#fff"/></linearGradient>
<linearGradient id=rimb x1=1 y1=0 x2=0 y2=1><stop offset=0 stop-color="#fff" stop-opacity=.95 /><stop offset=.5 stop-color="#cfccdb" stop-opacity=.35 /><stop offset=1 stop-color="#fff" stop-opacity=.12 /></linearGradient>
<linearGradient id=rimd x1=0 y1=0 x2=0 y2=1><stop offset=0 stop-color="#2b2a33"/><stop offset=1 stop-color="#f4f2fb"/></linearGradient>
<linearGradient id=riml x1=0 y1=0 x2=.7 y2=1><stop offset=0 stop-color="#fff" stop-opacity=.85 /><stop offset=.5 stop-color="#fff" stop-opacity=.22 /><stop offset=1 stop-color="#fff" stop-opacity=.8 /></linearGradient>
<filter id=glow x=-50% y=-50% width=200% height=200%><feGaussianBlur stdDeviation=5 result=b /><feMerge><feMergeNode in=b /><feMergeNode in=SourceGraphic /></feMerge></filter>
<filter id=sh x=-20% y=-20% width=140% height=160%><feGaussianBlur stdDeviation=16 /></filter><filter id=under x=-20% y=-20% width=140% height=160%><feGaussianBlur stdDeviation=6 /></filter>
<filter id=sh2 x=-40% y=-40% width=180% height=180%><feGaussianBlur stdDeviation=11 /></filter><linearGradient id=hotrim x1=0 y1=0 x2=1 y2=1><stop offset=0 stop-color='#fff' stop-opacity=.0 /><stop offset=.75 stop-color='#ffd9dd' stop-opacity=.2 /><stop offset=1 stop-color='#fff'/></linearGradient><filter id=ripple x=0 y=0 width=100% height=100%><feTurbulence type=fractalNoise baseFrequency=".11 .16" numOctaves=1 seed=5 result=n /><feDisplacementMap in=SourceGraphic in2=n scale=9 /></filter>
<filter id=grain x=0 y=0 width=100% height=100%><feTurbulence type=fractalNoise baseFrequency=.9 numOctaves=2 seed=2 /><feColorMatrix values="0 0 0 0 .5  0 0 0 0 .5  0 0 0 0 .5  1.6 0 0 0 -.55"/></filter></defs>
<path d="{B}" fill="url(#pb)"/><path d="{B}" fill="none" stroke="url(#rimb)" stroke-width=1.3 /></svg>
<div class=win></div>
<svg width=720 height=1560><rect x={WX} y={WY} width={WW} height={WH} fill=none stroke="url(#rimb)" stroke-width=1.2 />
<path d="{A}" transform="translate(0 16)" fill="#000" opacity=.7 filter="url(#sh)"/><path d="{A}" transform="translate(0 4)" fill="#ffd9e6" opacity=.75 filter="url(#under)"/><path d="{A}" fill="url(#pa)"/><path d="{A}" fill=none stroke="url(#rima)" stroke-width=1.3 />
{stars}{P(nm,K,lx,ly,'#08080b')}{dial}
<path d="M684 {ry-44}V{ry+step*5-24}" stroke="#0a0a0d" stroke-width=1.1 opacity=0 /></svg>
<div class=t style="left:36px;top:110px;font-size:18px;font-weight:660;letter-spacing:-.3px">50,000 gems</div><div class=t style="left:206px;top:110px;font-size:18px;font-weight:660;letter-spacing:-.3px">500K gold</div>
<div class=t style="right:36px;top:110px;font-size:18px;font-weight:560;letter-spacing:-.2px;word-spacing:15px">Quests Mail Settings</div>
<div class=t style="left:{DX-60}px;width:120px;text-align:center;top:{DY-19}px;font-size:25px;font-weight:700;color:#f3f1f8;letter-spacing:-.8px">41%</div><div class=t style="left:{DX-60}px;width:120px;text-align:center;top:{DY+10}px;font-size:11px;font-weight:560;color:#8d8a97">Idle chest</div>
{menu}
<div class=lens></div>
<svg width=720 height=1560><path d="{lens}" fill=none stroke="url(#riml)" stroke-width=1.3 /></svg>
<svg width=720 height=1560><circle cx="{FX}" cy="{FY}" r="{FR}" fill="#060509"/><circle cx="{FX}" cy="{FY}" r="{FR}" fill="none" stroke="#ff2f46" stroke-width="9" opacity=.55 filter="url(#sh2)"/><circle cx="{FX}" cy="{FY}" r="{FR}" fill="none" stroke="#ff4257" stroke-width="3.2" filter="url(#glow)"/><circle cx="{FX}" cy="{FY}" r="{FR-1}" fill="none" stroke="url(#hotrim)" stroke-width="2"/></svg>
<div class=t style="left:{FX-90}px;width:180px;text-align:center;top:{FY-24}px;font-size:36px;line-height:46px;font-weight:740;letter-spacing:-1.3px;color:#fff">Fight</div>
<div class=t style="right:{720-LX-LW+22}px;top:{LY+20}px;font-size:88px;line-height:92px;font-weight:780;letter-spacing:-4.5px;color:#f5f2fa">2-3</div>
<div class=t style="right:{720-LX-LW+24}px;top:{LY+122}px;font-size:19px;font-weight:600;letter-spacing:-.3px;color:#f0edf6">Molten Ford</div>
<div class=t style="right:{720-LX-LW+24}px;top:{LY+186}px;font-size:15px;font-weight:520;color:rgba(240,237,246,.78)">9.6K power. You have 16.4K</div>
<div style="left:36px;top:1230px;width:420px;font-size:17px;line-height:23px;font-weight:560;letter-spacing:-.25px;color:#e4e1ec">Once Heaven's executioner, she cut her<br>own wings rather than carry out one final<br>order. She still keeps the blade.</div>
<svg width=720 height=1560>{P(logo,172/lw,512,1233,'#e4e1ec')}</svg>
{nav}
<svg width=720 height=1560 style="mix-blend-mode:overlay;opacity:.42"><rect width=720 height=1560 filter="url(#grain)"/></svg>'''
open(sys.argv[1],'w').write(html)
