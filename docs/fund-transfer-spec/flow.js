<script>
(function(){
const $=id=>document.getElementById(id),F=$('flow');
const PEOPLE=[
 {id:'SK',name:'Sonia Khan',short:'Sonia',ac:'1021 4467 0912',star:1},
 {id:'MC',name:'Minhaz Chowdhury',short:'Minhaz',ac:'2140 3398 7710',star:1},
 {id:'RH',name:'Mostofa Ahmed',short:'Mostofa',ac:'3245 1231 238'},
 {id:'',ini:'SR',name:'Shafiq Rahman',short:'Shafiq',ac:'3221 4488 70'}];
const av=(p,cls='av')=>p.id?`<span class="${cls}"><img src="${PIC[p.id]}" alt=""></span>`:`<span class="${cls}">${p.ini}</span>`;

// money helpers (lakh system), checked below
const ONES=['','one','two','three','four','five','six','seven','eight','nine','ten','eleven','twelve','thirteen','fourteen','fifteen','sixteen','seventeen','eighteen','nineteen'],
 TENS=['','','twenty','thirty','forty','fifty','sixty','seventy','eighty','ninety'];
const w2=n=>n<20?ONES[n]:TENS[Math.floor(n/10)]+(n%10?'-'+ONES[n%10]:'');
const w3=n=>(n>=100?ONES[Math.floor(n/100)]+' hundred'+(n%100?' ':''):'')+(n%100?w2(n%100):'');
function raw(n){const p=[];[[1e7,'crore'],[1e5,'lakh'],[1e3,'thousand']].forEach(([v,l])=>{const q=Math.floor(n/v);if(q){p.push((q>=100?raw(q):w2(q))+' '+l);n%=v}});if(n)p.push(w3(n));return p.join(' ')}
const words=n=>{if(!n)return'';const s=raw(n);return s[0].toUpperCase()+s.slice(1)+' taka only'};
const fmt=n=>{const s=String(n),l=s.slice(-3),r=s.slice(0,-3);return (r?r.replace(/\B(?=(\d{2})+(?!\d))/g,',')+',':'')+l};
const feeOf=n=>Math.round(n*.01); // shortcut: 1% fee mirrors the ৳500-on-৳50,000 example; swap for the bank's real fee rules
console.assert(words(50000)=='Fifty thousand taka only'&&words(100000)=='One lakh taka only'&&fmt(2000000)=='20,00,000'&&fmt(50500)=='50,500','money helpers');

const ACC=[
 {k:'acc',ic:'building-bank',name:'Smart Savers',no:'4135',bal:2000000,type:'Savings'},
 {k:'acc',ic:'building-bank',name:'NCC Kotipoti',no:'8056',bal:345000,type:'Savings'},
 {k:'card',ic:'brand-visa',name:'Prepaid VISA',no:'8080',bal:12400,type:'Prepaid card*'},
 {k:'card',ic:'brand-mastercard',name:'Master Card',no:'3456',bal:69800,type:'Credit card*'}];
let acc=null;let step=1,rec=null,amt=0,note='',shown=0;
const ph=F,toastEl=$('ftoast');let tt;
const toast=m=>{toastEl.textContent=m;toastEl.classList.add('show');clearTimeout(tt);tt=setTimeout(()=>toastEl.classList.remove('show'),1300)};
ph.addEventListener('click',e=>{const el=e.target.closest('[data-t]');if(el)toast(el.dataset.t)});

// step 1: pick list
$('pick').innerHTML=`<div class="lab">Recent</div><div class="recs">${PEOPLE.map((p,i)=>`<div class="rc" data-p="${i}">${av(p)}${p.short}</div>`).join('')}</div>
 <div class="lab">Saved beneficiaries</div><div class="list gls">${PEOPLE.slice(0,3).map((p,i)=>`<div class="li" data-p="${i}" data-n="${p.name.toLowerCase()}">${av(p)}<div class="n"><b>${p.name}</b><span>A/C ${p.ac} · NCC PLC</span></div>${p.star?'<i class="ti ti-star-filled"></i>':''}</div>`).join('')}</div>`;
$('s1').addEventListener('click',e=>{const el=e.target.closest('[data-p]');if(el){rec=PEOPLE[+el.dataset.p];go(2)}});
$('match').onclick=()=>{rec=PEOPLE[3];go(2)};
$('acn').oninput=e=>{const v=e.target.value,d=v.replace(/\D/g,'');
 $('match').classList.toggle('show',d.length>=10); // shortcut: any 10+ digits "finds" Shafiq; real lookup is a bank API call
 const q=v.trim().toLowerCase();F.querySelectorAll('#s1 .li').forEach(li=>li.style.display=!q||d.length||li.dataset.n.includes(q)?'':'none')};

// step 2: amount
$('pad').innerHTML=['1','2','3','4','5','6','7','8','9','00','0','del'].map(k=>`<div class="k" data-k="${k}" role="button" aria-label="${k=='del'?'Delete':k}">${k=='del'?'<i class="ti ti-backspace"></i>':k}</div>`).join('');
function paintAmt(){$('avv').textContent=fmt(amt);$('aw').textContent=words(amt)||($('s2').classList.contains('kp')?'Enter an amount':'Tap to enter an amount');
 const f=$('af'),fee=feeOf(amt),c=$('c2'),over=!!acc&&amt+fee>acc.bal;
 f.className='fee'+(over?' err':'');
 f.innerHTML=over?'<i class="ti ti-alert-circle"></i>More than your balance':'';
 c.classList.toggle('off',!amt||over||!acc)}
$('pad').onclick=e=>{const k=e.target.closest('.k');if(!k)return;const v=k.dataset.k,s=amt?String(amt):'';
 amt=v=='del'?+(s.slice(0,-1)||0):(s+v).length>9?amt:+(s+v);paintAmt()};
$('qa').onclick=e=>{const s=e.target.closest('span');if(s){amt=+s.textContent.replace(/,/g,'');paintAmt()}};
$('note').onclick=()=>{note=note?'':'Rent · November';$('note').classList.toggle('set',!!note);$('note').querySelector('em').textContent=note||'Add note';toast(note?'Note added':'Note removed')};
$('c2').onclick=()=>go(3);
const setPad=on=>{$('s2').classList.toggle('kp',on);paintAmt()};
$('amtBox').onclick=()=>setPad(true);$('amtBox').onkeydown=e=>{if(e.key=='Enter'||e.key==' '){e.preventDefault();setPad(true)}};
$('s2').addEventListener('click',e=>{if(!e.target.closest('#pad,#amtBox,#qa,#c2'))setPad(false)});
const accLabel=a=>a.name+' ••'+a.no;
function paintFrom(){$('fromBtn').classList.toggle('empty',!acc);if(!acc){$('fromBtn').innerHTML='<i class="ti ti-building-bank ic"></i><b>Select account</b><i class="ti ti-chevron-down mut" style="margin-left:auto"></i>';$('fromBtn').setAttribute('aria-label','Select account to send from');return}$('fromBtn').innerHTML=`<i class="ti ti-${acc.ic} ic"></i><b>${accLabel(acc)}</b><span class="bl">৳${fmt(acc.bal)}</span><i class="ti ti-chevron-down mut"></i>`;$('fromBtn').setAttribute('aria-label','Send from '+accLabel(acc)+', balance ৳'+fmt(acc.bal))}
let accTab='acc';
function paintAccs(){const need=amt+feeOf(amt);
 $('accHint').textContent=amt?`Sending ৳${fmt(need)} including fee.`:'Choose which account the money leaves.';
 $('accTabs').classList.toggle('r',accTab=='card');$('accTabs').querySelectorAll('button').forEach(b=>b.setAttribute('aria-selected',b.dataset.k==accTab));
 $('accFn').style.opacity=accTab=='card'?1:0;
 $('accList').innerHTML=`<div class="al gls">${ACC.map((a,i)=>a.k!=accTab?'':`<div class="ar${a===acc?' on':''}" data-a="${i}" role="radio" aria-checked="${a===acc}" tabindex="0"><span class="ai2"><i class="ti ti-${a.ic}"></i></span><div class="n"><b>${a.name}</b><span class="${need>a.bal?'low':''}">••${a.no} · ${need>a.bal?'Low balance':a.type}</span></div><span class="bl2">৳${fmt(a.bal)}</span></div>`).join('')}</div>`}
$('accTabs').onclick=e=>{const b=e.target.closest('[data-k]');if(b){accTab=b.dataset.k;paintAccs()}};
const openAcc=()=>{accTab=acc?acc.k:'acc';paintAccs();F.classList.add('a')},closeAcc=()=>F.classList.remove('a');
$('fromBtn').onclick=openAcc;$('fromBtn').onkeydown=e=>{if(e.key=='Enter'||e.key==' '){e.preventDefault();openAcc()}};
const pickAcc=el=>{acc=ACC[+el.dataset.a];paintAccs();paintFrom();paintAmt();setTimeout(closeAcc,220)};
$('accList').onclick=e=>{const el=e.target.closest('[data-a]');if(el)pickAcc(el)};
$('accList').onkeydown=e=>{const el=e.target.closest('[data-a]');if(el&&(e.key=='Enter'||e.key==' ')){e.preventDefault();pickAcc(el)}};
paintFrom();

// step 3: hold ring
const ring=$('ring'),rc=$('rc'),ht=$('ht');let t0=0,raf=0,back=0,v=0;
let verified=false;
const setVerified=on=>{verified=on;$('holdBox').classList.toggle('lock',!on);ring.tabIndex=on?0:-1;ring.setAttribute('aria-disabled',!on);$('fid').style.display=on?'none':'';label()};
const label=()=>{const tot=fmt(amt+feeOf(amt));ht.textContent=!verified?'Verify to send':v>0&&v<1?'Keep holding…':'Hold to send';ring.setAttribute('aria-label',`Send ৳${tot} to ${rec?rec.name:''}`)};
const paintRing=()=>rc.style.strokeDashoffset=264*(1-v);
const tick=now=>{const was=v;v=Math.min(1,(now-t0)/1000);paintRing();if(was==0||Math.floor(was*4)!=Math.floor(v*4))navigator.vibrate&&navigator.vibrate(8);label();
 if(v>=1){ring.classList.remove('h');navigator.vibrate&&navigator.vibrate(30);go(5);return}raf=requestAnimationFrame(tick)};
const start=()=>{if(step!=4||!verified)return;cancelAnimationFrame(back);t0=performance.now()-v*1000;ring.classList.add('h');raf=requestAnimationFrame(tick)};
const stop=()=>{ring.classList.remove('h');cancelAnimationFrame(raf);if(v>=1)return;const s=v,b0=performance.now();
 const r=now=>{v=Math.max(0,s-(now-b0)/250);paintRing();label();if(v>0)back=requestAnimationFrame(r)};back=requestAnimationFrame(r)};
ring.addEventListener('pointerdown',e=>{ring.setPointerCapture(e.pointerId);start()});
['pointerup','pointercancel'].forEach(n=>ring.addEventListener(n,stop));
ring.addEventListener('keydown',e=>{if((e.key==' '||e.key=='Enter')&&!e.repeat){e.preventDefault();start()}});
ring.addEventListener('keyup',e=>{if(e.key==' '||e.key=='Enter')stop()});
const resetRing=()=>{cancelAnimationFrame(raf);cancelAnimationFrame(back);v=0;paintRing();label()};

// step 4: verify sheet
const cells=[...F.querySelectorAll('#otp b')];
const clearOtp=()=>{$('otp').classList.remove('ok');cells.forEach(c=>{c.textContent='';c.classList.remove('f')})};
$('fsug').onclick=()=>{clearOtp();'461084'.split('').forEach((d,i)=>setTimeout(()=>{cells[i].textContent=d;cells[i].classList.add('f');
 if(i==5)setTimeout(()=>{$('otp').classList.add('ok');setVerified(true)},200)},i*70))};
$('fid').onclick=()=>{toast('Verified with Face ID');setVerified(true)};
$('c3').onclick=()=>go(4);
F.querySelector('.dim').onclick=()=>F.classList.contains('a')?closeAcc():go(3);
let sec=119;setInterval(()=>{if(step!=4)return;sec=sec>0?sec-1:119;$('tmr').textContent='0'+Math.floor(sec/60)+':'+String(sec%60).padStart(2,'0')},1000);

// step 5: done
const tg=$('tg'),flip=()=>{tg.classList.toggle('off');tg.setAttribute('aria-checked',!tg.classList.contains('off'))};
tg.onclick=flip;tg.onkeydown=e=>{if(e.key==' '||e.key=='Enter'){e.preventDefault();flip()}};
function resetFlow(){acc=null;paintFrom();closeAcc();rec=null;amt=0;note='';$('acn').value='';$('match').classList.remove('show');$('note').classList.remove('set');$('note').querySelector('em').textContent='Add note';$('acn').oninput({target:$('acn')});paintAmt();go(1)}
$('dDone').onclick=()=>{const t='৳'+fmt(amt+feeOf(amt))+' sent to '+rec.short;closeFlow();setTimeout(()=>say(t),450)};

// trail + navigation
const chip=(inner,np,to,lbl)=>`<span class="tc${np?' np':''}" data-go="${to}" role="button" tabindex="0" aria-label="${lbl}">${inner}<i class="ti ti-check"></i></span>`;
function trail(){const c=[];
 if(step>=2&&rec)c.push(chip(av(rec)+rec.short,0,1,'Change recipient'));
 if(step>=3)c.push(chip('৳'+fmt(amt),1,2,'Change amount'));
 c.push(`<span class="tc now">${step==1?'To who?':step==2?'How much?':'Review'}</span>`);
 $('trail').innerHTML=c.join('');
 [...$('trail').children].forEach((el,i)=>{if(i>=shown-1)el.classList.add('pop')});shown=c.length}
$('trail').onclick=e=>{const el=e.target.closest('[data-go]');if(el)go(+el.dataset.go)};
$('back').onclick=()=>{if(step==1){closeFlow();return}go(step==4?3:step-1)};


function go(n){step=n;closeAcc();$('s2').classList.remove('kp');paintAmt();
 ['s1','s2','s3'].forEach((id,i)=>{const k=i+1,cur=Math.min(n,3);$(id).className='scr'+(k<cur?' past':k>cur?' fut':'')});
 $('s5').className='dn'+(n==5?'':' fut');
 ph.classList.toggle('v',n==4);
 if(n==4){clearOtp();sec=119;resetRing();setVerified(false)}
 $('back').innerHTML=`<i class="ti ti-${n==1?'x':'arrow-left'}"></i>`;
 if(n==3){$('rAv').innerHTML=av(rec);$('rNm').textContent=rec.name;$('rAc').textContent=rec.ac+' · NCC PLC';
  $('rAm').textContent='৳'+fmt(amt);$('rFee').textContent='৳'+fmt(feeOf(amt));$('rNote').textContent=note;$('rMeta').style.display=note?'':'none';$('rFrom').textContent=accLabel(acc)}
 if(n==5){$('dTot').textContent='৳'+fmt(amt+feeOf(amt));$('dTo').textContent='sent to '+rec.name;$('dAc').textContent=rec.ac+' · NCC PLC';
  $('dFrom').textContent=accLabel(acc);$('dSplit').textContent=`৳${fmt(amt)} + ৳${fmt(feeOf(amt))}`;$('dAv').innerHTML=av(rec);$('dFav').innerHTML=`Save ${rec.short} to favourites<span>Send again in one tap next time</span>`}
 if(n<5)trail();else shown=0;}
function closeFlow(){F.classList.remove('in');F.classList.add('gone');F.setAttribute('aria-hidden','true');setTimeout(resetFlow,520)}
window.openFlow=()=>{F.classList.remove('gone');F.classList.add('in');F.removeAttribute('aria-hidden');resetFlow()};
paintAmt();go(1);
})();
/* ===== v22 Scan & Pay: account QR carousel + scan → pay → success ===== */
(()=>{
const QA=[{n:'Smart Savers',no:'1209 4400 4135',a:'#6A63D6',b:'#2C2A78'},
          {n:'NCC Savers',no:'1209 4400 0009',a:'#A8445F',b:'#4D1222'},
          {n:'Current Account',no:'1209 4400 7720',a:'#C0904F',b:'#5E3F1A'}];
const q=id=>document.getElementById(id),track=q('qtrack'),dots=q('qdots'),W=258;
const rng=s=>()=>{s|=0;s=s+0x6D2B79F5|0;let t=Math.imul(s^s>>>15,1|s);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296};
function qrSvg(seed,ink="#fff"){const r=rng([...seed].reduce((h,c)=>h*31+c.charCodeAt(0)|0,7)),N=25;let d='';
  const fz=(x,y)=>(x<8&&y<8)||(x>16&&y<8)||(x<8&&y>16),mid=(x,y)=>x>8&&x<16&&y>8&&y<16;
