// Three more sets of ten pictures in the Tilted style: see, cards, objects.
// strip.html loads this file and draws a set with ?s=see, ?s=cards or ?s=objects. The helpers (say, win, panel, ...) are there.
// Rule for every set: the trackpad is shown once, in picture 1. After that each picture gets its own object.

const HUE={blue:'#0a7aff',yellow:'#f3c65b',ink:'#1d1f22',teal:'#0f4b55',mint:'#28c7aa',coral:'#f27458',sky:'#a8d3fb',pink:'#f6b9c4'};
const paper=()=>{R.setProperty('--bg','#ebeae6');R.setProperty('--glass','rgba(248,249,250,.93)')};
const P=i=>(i-1)*1440; // left side of picture i
const box=(cx,cy,w,h,r,inner,css='')=>`<div class="a" style="left:${cx-w/2}px;top:${cy-h/2}px;width:${w}px;height:${h}px;transform:rotate(${r}deg);${css}">${inner}</div>`;
const zoom=(x,y,k,inner)=>`<div class="a" style="left:${x}px;top:${y}px;transform:scale(${k});transform-origin:0 0">${inner}</div>`;
const photo=(p,x,y,w,h,r=0,rad=18,css='',inner='')=>`<div class="a sq" style="--r:${rad}px;left:${x}px;top:${y}px;width:${w}px;height:${h}px;transform:rotate(${r}deg);background:url(photos/${p}.jpg) center/cover;overflow:hidden;box-shadow:0 0 0 .75px rgba(0,0,0,.14),0 26px 54px rgba(10,20,24,.28),0 6px 14px rgba(10,20,24,.14);${css}">${inner}</div>`;
const card=(cx,cy,w,h,r,bg,inner,css='')=>`<div class="a sq" style="--r:${Math.min(w,h)*.085}px;left:${cx-w/2}px;top:${cy-h/2}px;width:${w}px;height:${h}px;transform:rotate(${r}deg);background:${bg};overflow:hidden;box-shadow:0 30px 60px rgba(10,20,24,.2),0 6px 16px rgba(10,20,24,.12);${css}">${inner}</div>`;
const mid=(x,y,inner)=>`<div class="a" style="left:${x}px;top:${y}px;transform:translate(-50%,-50%);display:grid;place-items:center">${inner}</div>`;

// The one trackpad of a set, with all four edges in use at the same time.
function pad4(cx,cy,w,r,marks=true,behind='',front=''){
 const h=w/1.4,t=w*.062,g=w*.022,e=2*g+t,q=t*.56;
 const bar=(x,y,bw,bh,c,lv,ver)=>`<div class="a" style="left:${x}px;top:${y}px;width:${bw}px;height:${bh}px;border-radius:99px;overflow:hidden"><div class="a" style="background:${c};border-radius:99px;${ver?`left:0;right:0;bottom:0;height:${lv*100}%`:`top:0;bottom:0;left:0;width:${lv*100}%`}"></div></div>`;
 const g1=(n,x,y,c)=>mid(x,y,sym(n,q,c));
 return box(cx,cy,w,h,r,behind+pad(w/2,h/2,w,0,{})+(marks?
  bar(g,e,t,h-2*e,HUE.yellow,.68,1)+bar(w-g-t,e,t,h-2*e,HUE.blue,.56,1)+bar(e,g,w-2*e,t,HUE.ink,.62)+bar(e,h-g-t,w-2*e,t,HUE.mint,1)
  +g1('sun.max.fill',g+t/2,h-e-t/2,'k')+g1('speaker.wave.2.fill',w-g-t/2,h-e-t/2,'w')+g1('light.max',e+t*.7,g+t/2,'w')
  +g1('backward.fill',w*.3,h-g-t/2,'k')+g1('playpause.fill',w*.5,h-g-t/2,'k')+g1('forward.fill',w*.7,h-g-t/2,'k'):'')+front);
}
// A Mac screen on its own, leaning. inner is drawn on its wallpaper.
const display=(cx,cy,w,h,r,p,inner,o={})=>box(cx,cy,w,h,r,`<div class="a sq" style="--r:30px;inset:0;background:#08090a;box-shadow:0 0 0 2px #b9bbbe,0 40px 80px rgba(20,24,30,.32)"><div class="a sq" style="--r:17px;inset:15px;overflow:hidden;background:url(photos/${p}.jpg) center/cover">${o.bar===false?'':bar(o.bh||38,(o.bh||38)/30)}${inner}</div></div>`);
// Two more kinds of windows, next to 'note' and 'photo' in strip.html
function pane(kind,x,y,w,h,k=1,r=0){
 const s=(t,css)=>`<div class="a" style="${css};white-space:nowrap">${t}</div>`;
 const D=['Mon','Tue','Wed','Thu','Fri'],E=[[0,1,2,'Ferry tickets',HUE.sky],[1,0,1,'Call Mia',HUE.yellow],[1,2,2,'Studio',HUE.mint],[2,1,1,'Lunch',HUE.pink],[3,0,2,'Pack bags',HUE.sky],[3,3,1,'Haircut',HUE.yellow],[4,1,3,'Trip to the coast','#f6a48f']];
 const top=112*k,cw=(w-40*k)/5,rh=(h-top)/4.2;
 const cal=s('December','left:'+26*k+'px;top:'+50*k+'px;font-size:'+28*k+'px;font-weight:650;letter-spacing:-.03em')+D.map((d,i)=>s(d+' '+(21+i),`left:${20*k+i*cw}px;width:${cw}px;top:${90*k}px;text-align:center;font-size:${13*k}px;font-weight:500;opacity:.6`)+(i?`<div class="a" style="left:${20*k+i*cw}px;top:${top}px;bottom:0;width:1px;background:rgba(0,0,0,.08)"></div>`:'')).join('')
  +E.map(([d,a,n,t,c])=>`<div class="a sq" style="--r:${8*k}px;left:${20*k+d*cw+4*k}px;top:${top+8*k+a*rh}px;width:${cw-8*k}px;height:${n*rh-6*k}px;background:${c};padding:${8*k}px ${9*k}px;font-size:${13.5*k}px;line-height:1.2;font-weight:600;letter-spacing:-.01em;overflow:hidden">${t}</div>`).join('');
 const M=[['Harbour office','Your ferry is booked','9:12'],['Noor','Photos from the weekend','8:47'],['Studio','New times for January','8:30'],['Book club','Next up: a short one','Tue'],['Jonas','Can you bring the tent?','Tue'],['Museum','Your tickets','Mon'],['Bakery','Order ready at ten','Mon']];
 const mail=s('Inbox',`left:${26*k}px;top:${50*k}px;font-size:${28*k}px;font-weight:650;letter-spacing:-.03em`)+M.map(([a,b,c],i)=>`<div class="a" style="left:${26*k}px;right:${24*k}px;top:${(98+i*62)*k}px;height:${62*k}px;border-top:1px solid rgba(0,0,0,.09);padding-top:${10*k}px;font-size:${15*k}px;line-height:1.35;white-space:nowrap"><b style="font-weight:650">${a}</b><span class="a" style="right:0;opacity:.5;font-size:${13*k}px">${c}</span><div style="opacity:.6">${b}</div></div>`).join('');
 return `<div class="a sq" style="--r:${17*k}px;left:${x}px;top:${y}px;width:${w}px;height:${h}px;overflow:hidden;transform:rotate(${r}deg);background:#fff;color:#1d1d1f;box-shadow:0 0 0 .75px var(--edge),0 22px 50px rgba(0,0,0,.26)">${kind==='cal'?cal:mail}${lights(k)}</div>`;
}
const place=(x,y,w,h,k=1)=>`<div class="a sq" style="--r:${17*k}px;left:${x}px;top:${y}px;width:${w}px;height:${h}px;background:rgba(10,122,255,.17);box-shadow:inset 0 0 0 3px rgba(10,122,255,.55)"></div>`;
const grip=(x,y,s,ver,bg='#0a7aff')=>`<div class="a" style="left:${x-s/2}px;top:${y-s/2}px;width:${s}px;height:${s}px;border-radius:50%;background:${bg};box-shadow:0 10px 26px rgba(0,30,80,.34);display:grid;place-items:center;${ver?'transform:rotate(90deg)':''}"><svg width="${s*.6}" height="${s*.6}" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M3.500 12h17M7.500 8l-4 4 4 4M16.500 8l4 4-4 4"/></svg></div>`;
const app=(n,x,y,s,r=0,css='')=>`<img class="a" src="video/dock/${n}.webp" style="left:${x}px;top:${y}px;width:${s}px;height:${s}px;transform:rotate(${r}deg);${css}">`;
// Three windows of one app, fanned out above the Dock
const fan=(x,y,w,r=0)=>[[-.8,.14,-8,'shoal/lencois'],[.8,.14,8,'farland/iceland'],[0,0,0,'shoal/hero-tall']].map(([dx,dy,a,p])=>photo(p,x+dx*w-w/2,y+dy*w,w,w*.66,a+r,14,'',`<div class="a" style="inset:0 0 auto 0;height:44px;background:linear-gradient(rgba(0,0,0,.4),transparent)"></div>${lights(.85)}`)).join('');

/* A. What you see: the things that change on the Mac */
function see(){paper();
 const lock=display(7960,610,860,560,-6,'farland/hero-wide',`<div class="a" style="inset:0;background:linear-gradient(rgba(60,24,8,.34),rgba(60,24,8,.1))"></div><div class="a" style="left:0;right:0;top:54px;text-align:center;color:#fff;font-weight:600;font-size:27px;letter-spacing:-.01em">Sunday, 27 December<div style="font-size:150px;line-height:1.02;letter-spacing:-.045em;font-weight:600">9:41</div></div>${mid(415,440,sym('lock.fill',50,'w'))}`,{bar:false});
 const shot=photo('farland/reef',8330,560,330,250,7,4,'border:12px solid #fff',''),marks=box(8495,685,390,310,7,[[0,0,'1px 0 0 1px'],[1,0,'1px 1px 0 0'],[0,1,'0 0 1px 1px'],[1,1,'0 1px 1px 0']].map(([a,b,c])=>`<div class="a" style="${a?'right':'left'}:0;${b?'bottom':'top'}:0;width:54px;height:54px;border:solid #0a7aff;border-width:${c.replace(/1px/g,'7px')};border-radius:${a?(b?'0 0 14px 0':'0 14px 0 0'):(b?'0 0 0 14px':'14px 0 0 0')}"></div>`).join(''));
 const lit=(st,f='')=>`<img src="video/keys-lit.webp" class="a" style="left:0;top:0;width:1000px;height:697px;${st}">`;
 const keys=(cx,y,w,r)=>`<div class="a" style="left:${cx-w/2}px;top:${y}px;width:1000px;height:697px;transform-origin:0 0;transform:scale(${w/1000}) rotate(${r}deg)"><div class="a" style="inset:1px;border-radius:37px;box-shadow:0 -10px 50px rgba(20,24,30,.3)"></div><img src="photos/macbook/macbook.webp" class="a" style="left:0;top:0;width:1000px;height:697px;filter:brightness(.3) contrast(1.15)"><div class="a" style="left:42px;right:42px;top:46px;height:352px;border-radius:12px;background:radial-gradient(60% 90% at 50% 40%,rgba(120,180,255,.32),transparent)"></div>${lit('filter:blur(5px);opacity:.9')}${lit('filter:blur(1.6px)')}${lit('')}</div>`;
 const cover=(p,x,y,s,r)=>photo(p,x-s/2,y-s/2,s,s,r,s*.07);
 return pad4(950,585,740,7)+icon(96,560,270,-7)+say(['Control your Mac','from the *edge*'],84,56,104)
 // 2: the corner of the screen where macOS shows the volume
 +display(2275,770,1240,800,-6,'farland/exuma',zoom(632,66,1.62,hud('MacBook Pro Speakers',SPK,.64,0,0,340)))+say(['Volume on','the *right*'],P(2)+84,60,124)
 // 3: one photo, dim on the left and bright on the right
 +photo('shoal/andros',3010,-150,1270,740,5,30,'',`<div class="a" style="inset:0 52% 0 0;background:rgba(4,8,14,.8)"></div><div class="a" style="inset:0 0 0 48%;background:linear-gradient(120deg,rgba(255,250,230,.3),rgba(255,250,230,.06))"></div><div class="a" style="left:calc(48% - 3px);top:0;bottom:0;width:6px;background:#fff"></div>${`<div class="a" style="left:calc(48% - 66px);top:440px;width:132px;height:132px;border-radius:50%;background:#fff;box-shadow:0 14px 34px rgba(0,0,0,.4);display:grid;place-items:center">${sym('sun.max.fill',74,'k')}</div>`}`)
 +say(['*Brightness*','on the left'],P(3)+84,640,116)
 // 4: only the keys, no trackpad
 +keys(5130,330,1500,4)+say(['Keyboard','light up *top*'],P(5)-84,54,116,{right:1})
 // 5: the records
 +cover('shoal/lencois',6000,620,300,-14)+cover('farland/shark-bay',7180,600,320,13)+cover('farland/exuma',6230,590,380,-8)+cover('farland/reef',6960,580,390,7)+cover('shoal/andros',6590,580,500,-1)+song(6370,760,440)
 +say(['Skip songs from the *bottom*'],P(5)+84,60,104)
 // 6: what a corner can do
 +lock+shot+marks+tile(7470,640,190,-9,'speaker.slash.fill','Mute sound',[HUE.mint,'#06343c','k'])+say(['Double-tap a *corner*'],P(7)-84,60,112,{right:1})
 // 7: windows fall into the places that are free
 +say(['Swipe windows','into *place*'],P(7)+720,56,112,{center:1})+win('note',8770,350,560,620,1.05)+pane('cal',9354,350,600,300,.92)+place(9354,674,600,296)+box(9490,790,470,300,-9,win('photo',0,0,470,300,1))+cursor(9560,700,30)
 // 8: one border, two windows
 +box(10830,650,1080,760,4,pane('mail',0,0,1080,310,1.2)+win('photo',0,322,1080,560,1.2)+grip(540,316,96,1))+say(['Resize two *together*'],P(8)+84,60,116)
 // 9: a real Dock, close up
 +say(['Swipe apps','in the *Dock*'],P(10)-84,56,116,{right:1})+fan(12020,300,330,-3)+box(12330,735,1330,232,-3,`<div class="panel sq" style="--r:58px;inset:0;width:auto"></div>${['finder','safari','messages','photos','notes','music'].map((n,i)=>app(n,20+i*216,10,212)+`<div class="a" style="left:${122+i*216}px;bottom:6px;width:8px;height:8px;border-radius:50%;background:${i<4?'rgba(0,0,0,.55)':'none'}"></div>`).join('')}`)+cursor(12050,740,52)
 // 10
 +say(['Every edge,','your *way*'],P(10)+84,60,124)+panel('settings',13870,60,480,5)+panel('editor',13370,390,430,-6);
}

// The volume, song and corner drawings. Set 1 uses them too.
function waves(cx,cy,w,h,r,x,y){const arcs=[...Array(8)].map((_,i)=>{const d=330+i*190;return `<div class="a" style="left:${x-d/2}px;top:${y-d/2}px;width:${d}px;height:${d}px;border-radius:50%;border:34px solid rgba(255,255,255,${i<5?1:.2})"></div>`}).join('');
 return card(cx,cy,w,h,r,HUE.blue,arcs+mid(x,y,sym('speaker.fill',118,'w')))}
const disc=(cx,cy,d,r)=>box(cx,cy,d,d,r,`<div class="a" style="inset:0;border-radius:50%;background:repeating-radial-gradient(circle,#1b1c1f 0 3px,#26282c 4px 6px);box-shadow:0 26px 54px rgba(10,20,24,.34)"></div><div class="a" style="inset:0;border-radius:50%;background:conic-gradient(from 20deg,transparent 0 6%,rgba(255,255,255,.2) 11%,transparent 17% 50%,transparent 55%,rgba(255,255,255,.16) 61%,transparent 67%)"></div><div class="a" style="inset:32%;border-radius:50%;background:url(photos/shoal/andros.jpg) center/cover"></div><div class="a" style="inset:48.4%;border-radius:50%;background:#ebeae6"></div>`);
const sleeve=(cx,cy,w,r)=>card(cx,cy,w,w,r,HUE.teal,zoom(0,0,w/660,mid(330,300,sym('music.note',176,'w'))+mid(330,560,`<div style="display:flex;gap:46px;align-items:center">${sym('backward.fill',44,'w','opacity:.55')}${sym('playpause.fill',50,'w','opacity:.55')}${sym('forward.fill',58,'w')}</div>`)));
function tap(cx,cy,w,r,h=w*76/90,k=w/900,y=360){const v=w/k;const rip=[150,330,520,720,930].map((d,i)=>`<div class="a" style="left:${v-60-d/2}px;top:${60-d/2}px;width:${d}px;height:${d}px;border-radius:50%;${i?`border:26px solid rgba(6,52,60,${[0,1,.55,.28,.13][i]})`:'background:#06343c'}"></div>`).join('');
 return card(cx,cy,w,h,r,HUE.mint,zoom(0,0,k,rip+mid(v-60,60,sym('speaker.slash.fill',50,'w'))+`<div class="a" style="left:64px;top:${y}px;color:#06343c;font-size:62px;line-height:1.08;font-weight:600;letter-spacing:-.04em;white-space:nowrap">Tap, tap.<br>Mute.</div>`))}

/* B. Colour cards: the small colour tiles, grown into posters */
function cards(){paper();
 const peek=(x,y,r,c,s,on,sx,sy)=>card(x,y,230,230,r,c,mid(115+sx,115+sy,sym(s,62,on)));
 const w=520,h=w/1.4;
 const rays=[...Array(16)].map((_,i)=>`<div class="a" style="left:-22px;top:-22px;width:44px;height:112px;border-radius:99px;background:${i>8?'#2c2108':'#fff'};transform:rotate(${i*22.5}deg) translateY(-330px)"></div>`).join('');
 const K=[['Q','W','E','R','T','Y'],['A','S','D','F','G','H'],['Z','X','C','V','B','N']];
 const keys=K.map((row,j)=>row.map((c,i)=>{const on=1-j*.12;return `<div class="a sq" style="--r:26px;left:${30+j*46+i*196}px;top:${50+j*196}px;width:180px;height:180px;background:linear-gradient(#2c2f34,#17181b);color:#fff;font-size:74px;font-weight:500;display:grid;place-items:center;text-shadow:0 0 26px rgba(140,205,255,.95),0 0 60px rgba(90,170,255,.8);box-shadow:0 0 0 2px #000,0 0 46px 6px rgba(80,165,255,${.62*on}),inset 0 2px 0 rgba(255,255,255,.14)">${c}</div>`}).join('')).join('');
 const slab=(x,y,w,h,c,css='')=>`<div class="a sq" style="--r:26px;left:${x}px;top:${y}px;width:${w}px;height:${h}px;background:${c};${css}">${[0,1,2].map(i=>`<div class="a" style="left:${24+i*30}px;top:24px;width:18px;height:18px;border-radius:50%;background:rgba(80,20,6,.28)"></div>`).join('')}</div>`;
 const line=(x,y,w,c)=>`<div class="a" style="left:${x}px;top:${y}px;width:${w}px;height:22px;border-radius:99px;background:${c}"></div>`;
 return pad4(930,578,w,7,true,peek(-20,h/2,-8,HUE.yellow,'sun.max.fill','k',-62,0)+peek(w+20,h/2,8,HUE.blue,'speaker.wave.2.fill','w',62,0)+peek(w/2,-14,4,HUE.ink,'light.max','w',0,-62)+peek(w/2,h+14,-5,HUE.mint,'playpause.fill','k',0,62))+icon(96,560,270,-7)+say(['Control your Mac','from the *edge*'],84,56,104)
 // 2: sound waves, five of eight are lit
 +waves(2440,700,860,820,7,150,470)+say(['Volume on','the *right*'],P(2)+84,60,124)
 // 3: half the sun is up
 +card(3840,200,1080,800,-5,HUE.yellow,`<div class="a" style="left:540px;top:430px;width:0;height:0">${rays}<div class="a" style="left:-190px;top:-190px;width:380px;height:380px;border-radius:50%;background:linear-gradient(90deg,#2c2108 50%,#fff 50%)"></div></div>`)+say(['*Brightness*','on the left'],P(3)+84,656,112)
 // 4: keys in the dark
 +card(5130,680,1210,700,4,'#0c0d0f',keys)+say(['Keyboard','light up *top*'],P(5)-84,54,116,{right:1})
 // 5: a record leaves its sleeve
 +disc(7010,600,610,0)+sleeve(6500,610,660,-5)+say(['Skip songs from the *bottom*'],P(5)+84,60,104)
 // 6: two taps in the corner of the card
 +tap(8010,650,900,5)+say(['Double-tap a *corner*'],P(7)-84,60,112,{right:1})
 // 7: one window is still on its way
 +card(9360,660,1180,680,-3,HUE.coral,slab(50,50,520,470,'#fff')+slab(600,50,530,220,'rgba(255,255,255,.6)')+`<div class="a sq" style="--r:26px;left:600px;top:300px;width:530px;height:220px;box-shadow:inset 0 0 0 5px rgba(255,255,255,.8)"></div>`+slab(400,320,460,230,HUE.ink,'transform:rotate(-9deg);box-shadow:0 24px 50px rgba(80,20,6,.42)').replaceAll('rgba(80,20,6,.28)','rgba(255,255,255,.3)'))+say(['Swipe windows','into *place*'],P(7)+720,56,112,{center:1})
 // 8: two cards, one border
 +box(10800,640,1120,640,5,card(330,320,660,640,0,HUE.sky,[0,1,2,3,4,5].map(i=>line(60,90+i*74,[330,480,430,500,390,250][i],i?'rgba(12,42,74,.22)':'#0c2a4a')).join(''))+card(903,320,434,640,0,HUE.ink,`<div class="a" style="inset:0;background:url(photos/shoal/hero-tall.jpg) center/cover"></div>`)+grip(673,320,150,0,HUE.blue))+say(['Resize two *together*'],P(8)+84,60,116)
 // 9: icons that jump, windows above them
 +card(12180,680,1240,640,-4,HUE.pink,`<div class="a" style="left:0;right:0;top:392px;bottom:0;background:#e994a4"></div>`+['finder','safari','messages','photos','music'].map((n,i)=>app(n,56+i*230,[250,150,250,250,250][i],210)).join(''))+fan(12080,240,330,-4)+cursor(11950,640,56)+say(['Swipe apps','in the *Dock*'],P(10)-84,56,116,{right:1})
 // 10: the same four cards as in picture 1, now around the panel, and in other places
 +box(13960,500,430,687,5,[[-30,200,-9,HUE.blue,'speaker.wave.2.fill','w',-62,0],[460,230,8,HUE.yellow,'sun.max.fill','k',62,0],[450,520,-6,HUE.ink,'light.max','w',62,0],[-28,500,7,HUE.mint,'playpause.fill','k',-62,0]].map(a=>peek(...a)).join('')+panel('editor',0,0,430))+say(['Every edge,','your *way*'],P(10)+84,60,124);
}

/* C. Objects: one 3D thing per picture (photos/objects) */
// The objects are white. An SVG filter gives them a colour: dark, middle and light tone.
const TONE={blue:['#003a94','#0a7aff','#8cc6ff'],yellow:['#a86a00','#f5be3c','#ffe9ae'],lit:['#c08a2a','#ffe6a0','#fffdf2'],mint:['#04705f','#28c7aa','#b2f3e2'],coral:['#97290f','#f27458','#ffc6b6'],teal:['#052a31','#15606c','#7fc0c6'],ink:['#050607','#2b2e33','#8b9097'],white:['#8f9296','#eceded','#ffffff'],pink:['#a84a5e','#f6b0bd','#ffe6ea'],sky:['#3f7fb8','#a8d3fb','#eef7ff']};
function tones(){const at=(c,i)=>parseInt(c.slice(1+i*2,3+i*2),16)/255;return `<svg width="0" height="0" class="a">${Object.entries(TONE).map(([n,[a,b,c]])=>`<filter id="t-${n}" color-interpolation-filters="sRGB" x="0" y="0" width="1" height="1"><feColorMatrix type="matrix" values=".3 .59 .11 0 0 .3 .59 .11 0 0 .3 .59 .11 0 0 0 0 0 1 0"/><feComponentTransfer>${['R','G','B'].map((ch,i)=>{const lo=at(a,i),m=at(b,i),hi=at(c,i),v=[...Array(21)].map((_,j)=>{const g=j/20;return g<.45?lo:g<.8?lo+(m-lo)*(g-.45)/.35:m+(hi-m)*Math.min(1,(g-.8)/.13)});return `<feFunc${ch} type="table" tableValues="${v.map(z=>z.toFixed(3)).join(' ')}"/>`}).join('')}</feComponentTransfer></filter>`).join('')}</svg>`}
const obj=(n,cx,cy,w,r=0,tone='white',sh=1,flip)=>`<img class="a" src="photos/objects/${n}.webp" style="left:${cx-w/2}px;top:${cy}px;width:${w}px;height:auto;transform:translateY(-50%) rotate(${r}deg)${flip?' scaleX(-1)':''};filter:url(#t-${tone}) drop-shadow(0 ${w*.05*sh}px ${w*.05*sh}px rgba(20,24,30,.24)) drop-shadow(0 ${w*.012*sh}px ${w*.012*sh}px rgba(20,24,30,.16))">`;
function objects(){paper();
 const w=680,h=w/1.4;
 const glow=(cx,cy,d,c)=>`<div class="a" style="left:${cx-d/2}px;top:${cy-d/2}px;width:${d}px;height:${d}px;border-radius:50%;background:radial-gradient(closest-side,${c},transparent)"></div>`;
 return tones()+pad4(950,590,w,7,false,'',obj('sun',40,h*.46,190,-10,'yellow')+obj('headphone',w-44,h*.5,200,4,'blue')+obj('bulb',w*.5,30,150,6,'lit')+obj('music',w*.5,h-34,140,-8,'mint'))+icon(96,560,270,-7)+say(['Control your Mac','from the *edge*'],84,56,104)
 // 2
 +obj('headphone',2440,610,800,6,'blue')+say(['Volume on','the *right*'],P(2)+84,60,124)+box(1830,690,560,180,-6,zoom(0,0,1.6,hud('MacBook Pro Speakers',SPK,.64,0,0,350)))
 // 3
 +obj('sun',3860,310,860,-8,'yellow')+obj('moon',3140,330,330,-14,'ink')+say(['*Brightness*','on the left'],P(3)+84,656,112)
 // 4
 +glow(4800,560,900,'rgba(255,214,110,.75)')+obj('bulb',4800,590,640,-10,'lit')+part('key',5200,440,560,MAP,5)+say(['Keyboard','light up *top*'],P(5)-84,54,116,{right:1})
 // 5
 +obj('backward',6030,500,380,-4,'teal')+obj('play',6500,480,430,0,'mint')+obj('forward',7030,510,520,4,'teal')+song(6210,680,560,-3)+say(['Skip songs from the *bottom*'],P(5)+84,60,104)
 // 6
 +obj('lock',7780,580,480,-8,'coral')+obj('camera',8310,630,520,6,'ink')+say(['Double-tap a *corner*'],P(7)-84,60,112,{right:1})
 // 7
 +say(['Swipe windows','into *place*'],P(7)+720,56,112,{center:1})+win('note',8790,360,540,640,1.05)+box(9700,520,500,320,5,win('photo',0,0,500,320,1))+obj('puzzle',9600,690,400,-8,'blue')
 // 8
 +box(10820,620,1080,560,-5,win('note',0,0,580,560,1.2)+win('photo',592,0,488,560,1.2))+obj('play',10746,640,210,-5,'yellow',1,1)+obj('play',10984,618,210,-5,'yellow')+say(['Resize two *together*'],P(8)+84,60,116)
 // 9
 +box(12240,720,1300,230,-3,`<div class="panel sq" style="--r:58px;inset:0;width:auto"></div>`)+obj('folder',11760,660,230,-3,'sky')+obj('explorer',12000,560,250,-3,'coral')+obj('mail',12250,640,230,-3,'white')+obj('picture',12490,625,240,-3,'yellow')+obj('music',12740,600,180,-3,'mint')+say(['Swipe apps','in the *Dock*'],P(10)-84,56,116,{right:1})
 // 10
 +panel('editor',13800,70,470,5)+obj('setting',13400,650,460,-8,'white')+obj('tool',13590,785,270,8,'coral')+say(['Every edge,','your *way*'],P(10)+84,60,124);
}
