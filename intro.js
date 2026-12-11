{
const NS='http://www.w3.org/2000/svg';
const C={skin:'#f2c6a5',hair:'#6b4a2e',top:'#9fc0e0',shirt:'#f4f6fb',pants:'#2b3a63',shoe:'#1a2036',phone:'#2a2f3a',rose:'#ff8fa3'};
const ease=x=>x<0?0:x>1?1:x*x*(3-2*x);
const lerp=(a,b,k)=>Array.isArray(a)?a.map((v,i)=>v+(b[i]-v)*k):a+(b-a)*k;
function at(kf,t){if(t<=kf[0].t)return kf[0];for(let i=0;i<kf.length-1;i++){const A=kf[i],B=kf[i+1];if(t<=B.t){const k=ease((t-A.t)/(B.t-A.t||1));const o={};for(const n in A)o[n]=n==='t'?t:(n in B?lerp(A[n],B[n],k):A[n]);return o}}return kf[kf.length-1]}
const P={down:{Re:[-30,-130],Rh:[-32,-94],Le:[30,-130],Lh:[32,-94]},
pocket:{Re:[-34,-126],Rh:[-22,-102],Le:[30,-130],Lh:[32,-94]},
hold:{Re:[-28,-118],Rh:[-6,-120],Le:[30,-130],Lh:[32,-94]},
finger:{Re:[-28,-118],Rh:[-6,-120],Le:[30,-128],Lh:[5,-151]},
part:{Re:[-28,-118],Rh:[-6,-120],Le:[34,-124],Lh:[16,-140]},
low:{Re:[-30,-108],Rh:[-8,-98],Le:[30,-130],Lh:[32,-94]}};
const k=(t,pose,o)=>Object.assign({t},P[pose],{ph:0,pp:[-22,-102],ps:.5,glow:0,frame:0,cam:0,link:0,fc:0,fcov:0,calm:0,tgt:0},o);
function el(p,tag,a){const e=document.createElementNS(NS,tag);for(const n in a)e.setAttribute(n,a[n]);p.appendChild(e);return e}
function build(svg,bg){
bg(svg);
const g=el(svg,'g',{});const r={};
r.LL=el(g,'path',{fill:'none',stroke:C.pants,'stroke-width':13,'stroke-linecap':'round','stroke-linejoin':'round'});
r.LR=el(g,'path',{fill:'none',stroke:C.pants,'stroke-width':13,'stroke-linecap':'round','stroke-linejoin':'round'});
r.FL=el(g,'ellipse',{rx:9,ry:4.5,fill:C.shoe});r.FR=el(g,'ellipse',{rx:9,ry:4.5,fill:C.shoe});
if(svg.id==='sB'){r.chairFront=null}
r.up=el(g,'g',{});
el(r.up,'path',{d:'M-26 -168 Q0 -176 26 -168 Q30 -130 24 -94 L-24 -94 Q-30 -130 -26 -168Z',fill:C.top});
el(r.up,'path',{d:'M-9 -171 L0 -156 L9 -171Z',fill:C.shirt});
el(r.up,'rect',{x:-5,y:-184,width:10,height:14,fill:C.skin});
el(r.up,'ellipse',{cx:0,cy:-200,rx:17,ry:21,fill:C.skin});
el(r.up,'path',{d:'M-18 -199 Q-21 -227 0 -227 Q21 -227 18 -199 Q16 -214 2 -215 Q-12 -213 -18 -199Z',fill:C.hair});
r.desk=null;
r.phone=el(g,'g',{});
el(r.phone,'rect',{x:-11,y:-20,width:22,height:40,rx:4,fill:C.phone});
el(r.phone,'rect',{x:0,y:-17,width:9,height:10,rx:3,fill:'#3b4150'});
el(r.phone,'circle',{cx:5,cy:-13,r:2.6,fill:'#0b0d12'});
r.AR=el(g,'path',{fill:'none',stroke:C.top,'stroke-width':11,'stroke-linecap':'round','stroke-linejoin':'round'});
r.AL=el(g,'path',{fill:'none',stroke:C.top,'stroke-width':11,'stroke-linecap':'round','stroke-linejoin':'round'});
r.HR=el(g,'circle',{r:5.5,fill:C.skin});r.HL=el(g,'circle',{r:5.5,fill:C.skin});
r.glow=el(g,'circle',{fill:C.rose,opacity:0});
r.frame=el(g,'rect',{fill:'none',stroke:'#a892c4','stroke-width':2,'stroke-dasharray':'6 5',rx:8,opacity:0});
r.g=g;return r}
function render(r,s,t,o){
const S=o.scale,F=o.floor,X=s.x;const sit=s.sit||0,up=sit*o.sitDrop;
let bob=0,wl=0,wr=0,sw=0;if(s.walk>0.5){const ph=t*7;bob=-2.5*Math.abs(Math.sin(ph));wl=Math.max(0,Math.sin(ph));wr=Math.max(0,-Math.sin(ph));sw=Math.sin(ph)*5}
const T=([px,py],u)=>[X+S*px,F+S*(py+(u?up:0))+bob*S];
const kneeS=[[-12,-48],[12,-48]],kneeD=[[-16,-56],[16,-56]],footS=[[-13,0],[13,0]],footD=[[-18,-8],[18,-8]];
['L','R'].forEach((side,i)=>{const lift=i?wr:wl;const hip=[i?11:-11,-96+up];const kn=lerp(kneeS[i],kneeD[i],sit);kn[1]-=6*lift;const ft=lerp(footS[i],footD[i],sit);ft[1]-=7*lift;
const a=T(hip,0),b=T(kn,0),c=T(ft,0);r['L'+side].setAttribute('d',`M${a}L${b}L${c}`);const f=r['F'+side];f.setAttribute('cx',c[0]+(i?3:-3)*S);f.setAttribute('cy',c[1]+3*S);f.setAttribute('rx',9*S);f.setAttribute('ry',4.5*S)});
r.up.setAttribute('transform',`translate(${X} ${F+S*up+bob*S}) scale(${S})`);
const arm=(sh,e,h,path,hand,swing)=>{const a=T(sh,1),b=T([e[0]+swing*.5,e[1]],1),c=T([h[0]+swing,h[1]],1);path.setAttribute('d',`M${a}L${b}L${c}`);path.setAttribute('stroke-width',11*S);hand.setAttribute('cx',c[0]);hand.setAttribute('cy',c[1]);hand.setAttribute('r',5.5*S)};
arm([-23,-164],s.Re,s.Rh,r.AR,r.HR,s.walk>0.5?sw:0);arm([23,-164],s.Le,s.Lh,r.AL,r.HL,s.walk>0.5?-sw:0);
const mix=(a,b,q)=>{const h=x=>[1,3,5].map(i=>parseInt(x.substr(i,2),16));const A=h(a),B=h(b);return'rgb('+A.map((v,i)=>Math.round(v+(B[i]-v)*q)).join(',')+')'};
const AMB='#ffcf6e',GRN='#7fd1b9',GRY='#6d7391';
const pp=T(s.pp,1);r.phone.setAttribute('transform',`translate(${pp}) scale(${S*s.ps})`);r.phone.setAttribute('opacity',s.ph);
const lens=T([s.pp[0]+5*s.ps,s.pp[1]-13*s.ps],1);let beat=0;if(s.calm>=0.99){beat=Math.exp(-(t%0.86)/0.14)}
const full=s.fcov>=0.5;r.glow.setAttribute('fill',full?'#ff8fa3':AMB);r.glow.setAttribute('cx',lens[0]);r.glow.setAttribute('cy',lens[1]);
r.glow.setAttribute('r',S*((full?6:3.5)+4*beat));r.glow.setAttribute('opacity',(s.glow*(full?0.55+0.35*beat:0.8)).toFixed(2));
const hd=T([0,-203],1);r.frame.setAttribute('x',hd[0]-30*S);r.frame.setAttribute('y',hd[1]-34*S);r.frame.setAttribute('width',60*S);r.frame.setAttribute('height',66*S);r.frame.setAttribute('opacity',s.frame);r.frame.setAttribute('stroke',mix(AMB,GRN,s.fc));
if(r.panel)updPanel(r.panel,s)}
function el2(p,tag,a,txt){const e=el(p,tag,a);if(txt)e.textContent=txt;return e}
function panel(svg,x,y,fs){const g=el(svg,'g',{transform:`translate(${x} ${y})`,opacity:0});const w=fs*16.5,rh=fs*1.9;
el(g,'rect',{x:0,y:0,width:w,height:rh*3+fs*0.9,rx:fs*0.8,fill:'rgba(10,14,30,.6)'});const rows=['Gesicht','Finger','Ruhe'].map((n,i)=>{const cy=fs*0.45+rh*i+rh/2;
const dot=el(g,'circle',{cx:fs*1.1,cy,r:fs*0.36,fill:'#6d7391'});el2(g,'text',{x:fs*2,y:cy+fs*0.36,'font-family':'Inter, sans-serif','font-size':fs,fill:'#f6f1f7'},n);
const st=el2(g,'text',{x:w-fs*0.8,y:cy+fs*0.36,'text-anchor':'end','font-family':'Inter, sans-serif','font-size':fs*0.9,fill:'#b9adbf'},'');
let bar=null;if(i===2){el(g,'rect',{x:fs*5.4,y:cy-fs*0.18,width:fs*3,height:fs*0.36,rx:fs*0.18,fill:'#2f3555'});bar=el(g,'rect',{x:fs*5.4,y:cy-fs*0.18,width:0,height:fs*0.36,rx:fs*0.18,fill:'#ffcf6e'})}
return{dot,st,bar}});return{g,rows,fs}}
function setRow(r,col,txt){r.dot.setAttribute('fill',col);if(r.st.textContent!==txt)r.st.textContent=txt}
function updPanel(p,s){const AMB='#ffcf6e',GRN='#7fd1b9',GRY='#6d7391';p.g.setAttribute('opacity',Math.min(1,s.frame+s.ph).toFixed(2));
const[f,fi,ru]=p.rows;
if(s.frame<0.3)setRow(f,GRY,'');else if(s.fc<0.5)setRow(f,AMB,'ausrichten');else setRow(f,GRN,'Kontakt');
if(s.glow<0.3)setRow(fi,GRY,'');else if(s.fcov<0.5)setRow(fi,AMB,'ganz auflegen');else setRow(fi,GRN,'Kontakt');
const bw=p.fs*3;ru.bar.setAttribute('width',(bw*Math.min(1,s.calm)).toFixed(1));ru.bar.setAttribute('fill',s.calm>=0.99?GRN:AMB);
if(s.calm<=0.01)setRow(ru,GRY,'');else if(s.calm<0.99)setRow(ru,AMB,'halten');else setRow(ru,GRN,'konzentriert')}
function caption(svg,x,y,size,fill){return el(svg,'text',{x,y,'text-anchor':'middle','font-family':'Inter, sans-serif','font-size':size,fill:fill||'#f6f1f7','font-weight':500})}
function chip(svg,x,y,txt,col){const g=el(svg,'g',{opacity:0});el(g,'rect',{x,y,width:txt.length*7.4+30,height:26,rx:13,fill:'rgba(10,14,30,.6)'});el(g,'circle',{cx:x+14,cy:y+13,r:4.5,fill:col});el2(g,'text',{x:x+24,y:y+17.5,'font-family':'Inter, sans-serif','font-size':13,fill:'#f6f1f7'},txt);return g}
const X0={ph:1,pp:[0,-140],ps:1};
/* Szene A: nur Smartphone */
const sA=document.getElementById('sA');
const rA=build(sA,svg=>{el(svg,'rect',{x:0,y:0,width:300,height:520,fill:'#1d2a52'});
el(svg,'path',{d:'M0 300 L0 250 L30 250 L30 228 L58 228 L58 262 L84 262 L84 214 L120 214 L120 258 L150 258 L150 236 L190 236 L190 270 L222 270 L222 222 L256 222 L256 256 L300 256 L300 300Z',fill:'#24346a'});
el(svg,'rect',{x:0,y:300,width:300,height:220,fill:'#2b3e78'});el(svg,'ellipse',{cx:150,cy:470,rx:70,ry:9,fill:'#22336a'})});
rA.panel=panel(sA,12,12,12);
const capA=caption(sA,150,505,14);
const A=(t,pose,o)=>k(t,pose,Object.assign({x:150},o));
const KA=[k(0,'down',{x:-50,walk:1}),k(3.2,'down',{x:150,walk:1}),A(3.3,'down'),
A(4.3,'pocket',{ph:1}),A(5.5,'low',{ph:1,pp:[0,-118],ps:1,frame:1}),A(6.8,'low',{ph:1,pp:[0,-118],ps:1,frame:1}),
A(7.9,'hold',Object.assign({frame:1,fc:1},X0)),A(8.4,'hold',Object.assign({frame:1,fc:1},X0)),
A(9.4,'part',Object.assign({frame:1,fc:1,glow:1},X0)),A(10.6,'part',Object.assign({frame:1,fc:1,glow:1},X0)),
A(11.4,'finger',Object.assign({frame:1,fc:1,glow:1,fcov:1},X0)),A(12,'finger',Object.assign({frame:1,fc:1,glow:1,fcov:1},X0)),
A(15.5,'finger',Object.assign({frame:1,fc:1,glow:1,fcov:1,calm:1},X0)),A(22,'finger',Object.assign({frame:1,fc:1,glow:1,fcov:1,calm:1},X0))];
const CA=[[0,''],[3.3,'Nehmen Sie Ihr Handy.'],[5.5,'Etwas höher, bis zur Brust.'],[7.9,'Gut, die Kamera sieht Sie.'],[8.6,'Zeigefinger auf die Kamera hinten.'],[10,'Ganz auflegen, ohne Druck.'],[11.5,'Kontakt. Jetzt ruhig halten.'],[15.6,'Gut so. Ihr Puls kommt an.']];
/* Szene B: Computer mit Webcam */
const sB=document.getElementById('sB');
const rB=build(sB,svg=>{el(svg,'rect',{x:0,y:0,width:800,height:440,fill:'#1d2a52'});
el(svg,'rect',{x:560,y:40,width:190,height:150,rx:6,fill:'#16224a'});
el(svg,'path',{d:'M560 190 L560 150 L590 150 L590 128 L622 128 L622 160 L650 160 L650 112 L690 112 L690 150 L720 150 L720 136 L750 136 L750 190Z',fill:'#2b3e78'});
el(svg,'rect',{x:560,y:40,width:190,height:150,rx:6,fill:'none',stroke:'#2e427e','stroke-width':6});
el(svg,'rect',{x:340,y:236,width:120,height:130,rx:22,fill:'#2c3e70'})});
const deskB=el(sB,'g',{});el(deskB,'rect',{x:0,y:338,width:800,height:102,fill:'#c9d6ea'});el(deskB,'rect',{x:0,y:338,width:800,height:8,fill:'#e3ebf6'});
const tgt=el(sB,'g',{opacity:0});el(tgt,'ellipse',{cx:400,cy:189,rx:46,ry:52,fill:'none',stroke:'#f6f1f7','stroke-width':2,'stroke-dasharray':'3 6'});el(tgt,'line',{x1:372,y1:183,x2:428,y2:183,stroke:'#f6f1f7','stroke-width':1.5,opacity:.6});
el2(tgt,'text',{x:400,y:122,'text-anchor':'middle','font-family':'Inter, sans-serif','font-size':13,fill:'#f6f1f7'},'Augen auf die Linie');
[rB.phone,rB.AR,rB.AL,rB.HR,rB.HL,rB.glow,rB.frame].forEach(n=>sB.appendChild(n));
rB.panel=panel(sB,18,18,14);
const capB=caption(sB,400,400,18,'#1d2a52');const camB=chip(sB,18,120,'Kamera aktiv','#ff5a73');const linkB=chip(sB,18,152,'Handy verbunden','#7fd1b9');
const Bk=(t,pose,o)=>k(t,pose,Object.assign({x:400,sit:1,cam:1,frame:1},o));
const XB={ph:1,pp:[0,-138],ps:1};
const KB=[k(0,'down',{x:-60,walk:1}),k(3.5,'down',{x:366,walk:1}),k(3.6,'down',{x:366}),k(4.8,'down',{x:366,sit:1}),
k(5.3,'down',{x:366,sit:1,cam:1}),k(6.1,'down',{x:366,sit:1,cam:1,frame:1,tgt:1}),k(6.9,'down',{x:366,sit:1,cam:1,frame:1,tgt:1}),
Bk(8.3,'down',{tgt:1,fc:0}),Bk(8.6,'down',{fc:1}),Bk(9.4,'down',{fc:1}),
Bk(10.4,'pocket',{fc:1,ph:1}),Bk(11.6,'hold',Object.assign({fc:1},XB)),
Bk(12.6,'part',Object.assign({fc:1,glow:1},XB)),Bk(13.8,'part',Object.assign({fc:1,glow:1},XB)),
Bk(14.6,'finger',Object.assign({fc:1,glow:1,fcov:1},XB)),Bk(15.4,'finger',Object.assign({fc:1,glow:1,fcov:1,link:1},XB)),
Bk(19.4,'finger',Object.assign({fc:1,glow:1,fcov:1,link:1,calm:1},XB)),Bk(26,'finger',Object.assign({fc:1,glow:1,fcov:1,link:1,calm:1},XB))];
const CB=[[0,''],[3.6,'Setzen Sie sich bequem hin.'],[5.4,'Bringen Sie Ihre Augen auf die Linie.'],[8.6,'Gut, die Kamera sieht Sie.'],[9.6,'Nehmen Sie Ihr Handy.'],[11.7,'Zeigefinger auf die Rückkamera.'],[12.9,'Ganz auflegen, ohne Druck.'],[14.7,'Kontakt. Jetzt ruhig halten und atmen.'],[19.5,'Gesicht und Finger: beide Signale sind da.']];
const capAt=(L,t)=>{let c='';for(const[x,s]of L)if(t>=x)c=s;return c};
const reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;
let t0=null;const LA=22,LB=26;
function frame(ts){if(t0===null)t0=ts;let t=(ts-t0)/1000;const fx=/^#t(\d+)/.exec(location.hash);if(fx)t=+fx[1];
let tA=t%LA,tB=t%LB;if(reduce){tA=20;tB=24}
const a=at(KA,tA);render(rA,a,tA,{scale:1.55,floor:468,sitDrop:0});
const ca=capAt(CA,tA);if(capA.textContent!==ca)capA.textContent=ca;
const b=at(KB,tB);render(rB,b,tB,{scale:1.45,floor:420,sitDrop:44});tgt.setAttribute('opacity',(b.tgt*(1-b.fc)).toFixed(2));
const cb=capAt(CB,tB);if(capB.textContent!==cb)capB.textContent=cb;camB.setAttribute('opacity',b.cam.toFixed(2));linkB.setAttribute('opacity',b.link.toFixed(2));
const fd=(x,L)=>x>L-0.8?(L-x)/0.8:x<0.6?x/0.6:1;sA.style.opacity=reduce?1:fd(tA,LA);sB.style.opacity=reduce?1:fd(tB,LB);
if(!reduce)requestAnimationFrame(frame)}
requestAnimationFrame(frame);
document.getElementById('again').addEventListener('click',()=>{t0=null;if(reduce)requestAnimationFrame(frame)});
}
