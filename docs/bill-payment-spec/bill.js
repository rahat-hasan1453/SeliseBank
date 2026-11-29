q('pdshare').onclick=()=>toast('Receipt share sheet opens');
q('pddone').onclick=()=>{const d=q('paydone');d.classList.remove('in');d.setAttribute('aria-hidden','true');
  const li=document.createElement('div');li.className='hi new';
  li.innerHTML=`<span class="ic"><i class="ti ti-qrcode"></i></span><div class="tx"><b>Paid <em>Starbucks</em></b><small>Just now · ${SRC[from].n}</small></div><div class="am">${q('pdamt').textContent.replace('৳','- ৳')}<small>QR payment</small></div>`;
  q('qlist').prepend(li);toast('Payment added to history')};
})();
/* ===== v22 Bill payment: biller → details → amount → review → verify → done ===== */
(()=>{
const $=id=>document.getElementById(id),B=$('bill');
// shortcut: generic initial badges stand in for biller logos; swap in real brand assets when licensed
const CATS=[
 {k:'Electricity',ic:'bolt',type:'Electricity bill',billers:[['DPDC Postpaid','DP','#1F6FD1'],['DESCO Prepaid','DE','#0E8F7E'],['BPDB Postpaid','BP','#B8452F'],['NESCO Prepaid','NE','#6A4FC9']]},
 {k:'Gas',ic:'flame',type:'Gas bill',billers:[['Titas Gas Postpaid (Non-metered)','TG','#C33B3B','titas'],['Titas Gas Postpaid (Metered)','TG','#A3302F','titas'],['Karnaphuli Gas','KG','#2468B8','karnaphuli'],['Jalalabaad Gas','JG','#B43C52','jalalabaad']]},
 {k:'Water',ic:'droplet',type:'Water bill',billers:[['Dhaka WASA','DW','#1D8FC9'],['Chattogram WASA','CW','#1C7AA8'],['Khulna WASA','KW','#2A6EA0']]},
 {k:'Internet & TV',ic:'device-tv',type:'Internet & TV bill',billers:[['Link3 Broadband','L3','#E0582A'],['Carnival Internet','CI','#7A3FC2'],['Akash DTH','AK','#2E5BD6']]}];
const SAVED=[{n:'Home gas',c:1,b:0,cust:'1277640'},{n:'Home electricity',c:0,b:0,cust:'20418836'}];
const ACC=[
 {k:'acc',ic:'building-bank',name:'Smart Savers',no:'4135',bal:2000000,type:'Savings'},
 {k:'acc',ic:'building-bank',name:'NCC Kotipoti',no:'8056',bal:345000,type:'Savings'},
 {k:'card',ic:'brand-visa',name:'Prepaid VISA',no:'8080',bal:12400,type:'Prepaid card*'},
 {k:'card',ic:'brand-mastercard',name:'Master Card',no:'3456',bal:69800,type:'Credit card*'}];
const PERIODS=['Sep 2026','Oct 2026','Nov 2026'];
const fmt=n=>{const s=String(n),l=s.slice(-3),r=s.slice(0,-3);return (r?r.replace(/\B(?=(\d{2})+(?!\d))/g,',')+',':'')+l};
const ONES=['','one','two','three','four','five','six','seven','eight','nine','ten','eleven','twelve','thirteen','fourteen','fifteen','sixteen','seventeen','eighteen','nineteen'],TENS=['','','twenty','thirty','forty','fifty','sixty','seventy','eighty','ninety'];
const w2=n=>n<20?ONES[n]:TENS[Math.floor(n/10)]+(n%10?'-'+ONES[n%10]:''),w3=n=>(n>=100?ONES[Math.floor(n/100)]+' hundred'+(n%100?' ':''):'')+(n%100?w2(n%100):'');
function raw(n){const p=[];[[1e5,'lakh'],[1e3,'thousand']].forEach(([v,l])=>{const q=Math.floor(n/v);if(q){p.push(w2(q)+' '+l);n%=v}});if(n)p.push(w3(n));return p.join(' ')}
const words=n=>{const s=raw(n);return s?s[0].toUpperCase()+s.slice(1)+' taka only':''};
// shortcut: bill amount is derived from the biller + customer number; a real app fetches it from the biller API
const billOf=(bi,cust)=>{const h=[...(bi[0]+cust)].reduce((a,c)=>a*31+c.charCodeAt(0)|0,7);return bi[0].includes('Non-metered')?1080:600+Math.abs(h)%2400};
console.assert(fmt(1898)=='1,898'&&words(1080)=='One thousand eighty taka only'&&billOf(['Titas Gas Postpaid (Non-metered)'],'1')==1080,'bill helpers');

let cat=0,bi=null,acc=null,per=1,step=1,shown=0,amt=0,sur=0,saved=false;
const toastEl=$('btoast');let tt;
const toast=m=>{toastEl.textContent=m;toastEl.classList.add('show');clearTimeout(tt);tt=setTimeout(()=>toastEl.classList.remove('show'),1500)};
B.addEventListener('click',e=>{const el=e.target.closest('[data-t]');if(el)toast(el.dataset.t)});
const lg=(b,s='')=>b[3]?`<span class="lg lgo${s}" aria-hidden="true"><img class="${b[3]}" src="assets/bill/${b[3]}.png" alt=""></span>`:`<span class="lg${s}" style="--c:${b[2]}" aria-hidden="true">${b[1]}</span>`;
const key=(el,fn)=>{el.onclick=fn;el.onkeydown=e=>{if(e.key=='Enter'||e.key==' '){e.preventDefault();fn(e)}}};

// step 1: pick a biller
function paint1(){const C=CATS[cat],q=$('bQ').value.trim().toLowerCase();
 $('bCats').innerHTML=CATS.map((c,i)=>`<button role="tab" data-c="${i}" aria-selected="${i==cat}"><i class="ti ti-${c.ic}"></i>${c.k}</button>`).join('');
 const sv=SAVED.filter(s=>s.c==cat);
 $('bSaved').innerHTML=sv.length&&!q?`<div class="lab">Saved billers</div><div class="svd">${sv.map(s=>`<span class="gls" data-s="${SAVED.indexOf(s)}" role="button" tabindex="0">${lg(CATS[s.c].billers[s.b],' s')}<div><b>${s.n}</b><small>${s.cust}</small></div></span>`).join('')}</div>`:'';
 const list=C.billers.map((b,i)=>[b,i]).filter(([b])=>!q||b[0].toLowerCase().includes(q));
 $('bAllLab').textContent=C.k+' billers';
 $('bList').innerHTML=list.length?list.map(([b,i])=>`<div class="li" data-b="${i}" role="button" tabindex="0">${lg(b)}<div class="n"><b>${b[0]}</b><span>${C.k}</span></div><i class="ti ti-chevron-right"></i></div>`).join(''):'<div class="none">No billers match “'+q.replace(/</g,'')+'”</div>'}
$('bCats').onclick=e=>{const b=e.target.closest('[data-c]');if(b){cat=+b.dataset.c;$('bQ').value='';paint1();$('bTitle').textContent=CATS[cat].k}};
$('bQ').oninput=paint1;
const choose=(i,cust='')=>{bi=CATS[cat].billers[i];$('bCust').value=cust;go(2)};
const pick1=e=>{const s=e.target.closest('[data-s]'),b=e.target.closest('[data-b]');if(s){const v=SAVED[+s.dataset.s];choose(v.b,v.cust)}else if(b)choose(+b.dataset.b)};
$('b1').addEventListener('click',pick1);$('b1').addEventListener('keydown',e=>{if((e.key=='Enter'||e.key==' ')&&e.target.closest('[data-s],[data-b]')){e.preventDefault();pick1(e)}});

// step 2: details
const accLabel=a=>a.name+' ••'+a.no;
function paintFrom(){const f=$('bFrom');f.classList.toggle('empty',!acc);
 f.innerHTML=acc?`<i class="ti ti-${acc.ic} ic"></i><b>${accLabel(acc)}</b><span class="bl">৳${fmt(acc.bal)}</span><i class="ti ti-chevron-down mut"></i>`:'<i class="ti ti-building-bank ic"></i><b>Select account</b><i class="ti ti-chevron-down mut" style="margin-left:auto"></i>';
 f.setAttribute('aria-label',acc?'Pay from '+accLabel(acc):'Select account to pay from')}
function paintPer(){$('bPer').innerHTML=PERIODS.map((p,i)=>`<span role="radio" tabindex="0" data-p="${i}" aria-checked="${i==per}">${p}</span>`).join('')}
const pickPer=e=>{const s=e.target.closest('[data-p]');if(s){per=+s.dataset.p;paintPer()}};
$('bPer').onclick=pickPer;$('bPer').onkeydown=e=>{if(e.key=='Enter'||e.key==' '){e.preventDefault();pickPer(e)}};
const custOk=()=>/^\d{6,12}$/.test($('bCust').value),mobOk=()=>/^01[3-9]\d{8}$/.test($('bMob').value);
function check2(){$('bc2').classList.toggle('off',!(acc&&custOk()&&mobOk()))}
['bCust','bMob'].forEach(id=>{const el=$(id);el.oninput=()=>{el.value=el.value.replace(/\D/g,'');el.parentNode.classList.remove('bad');check2()};
 el.onblur=()=>el.parentNode.classList.toggle('bad',!!el.value&&!(id=='bCust'?custOk():mobOk()))});
const flip=(el,fn)=>key(el,()=>{el.classList.toggle('off');const on=!el.classList.contains('off');el.setAttribute('aria-checked',on);fn&&fn(on)});
const pill=(el,off,onTxt,fn)=>key(el,()=>{const on=!el.classList.contains('set');el.classList.toggle('set',on);el.setAttribute('aria-pressed',on);el.querySelector('em').textContent=on?onTxt:off;fn(on)});
pill($('bNote'),'Add remarks','Remarks added',on=>{$('bRmk').classList.toggle('on',on);if(on)$('bRm').focus();else $('bRm').value=''});
pill($('bSch'),'Schedule payment','Monthly · 10th',on=>toast(on?'Pays automatically on the 10th of every month':'Schedule removed'));
$('bc2').onclick=()=>{$('iLg').innerHTML=lg(bi);$('iName').textContent=bi[0];$('iCat').textContent=CATS[cat].k;$('iType').textContent=CATS[cat].type;$('iPer').textContent=PERIODS[per];$('iCust').textContent=$('bCust').value;$('iMob').textContent=$('bMob').value;B.classList.add('i')};
const closeInf=()=>B.classList.remove('i');
$('iEdit').onclick=closeInf;$('iOk').onclick=()=>{closeInf();go(3)};

// account sheet (same as Fund Transfer)
let accTab='acc';
function paintAccs(){$('bAccHint').textContent=amt?`Paying ৳${fmt(amt+sur)} for this bill.`:'Choose which account pays this bill.';
 $('bAccTabs').classList.toggle('r',accTab=='card');$('bAccTabs').querySelectorAll('button').forEach(b=>b.setAttribute('aria-selected',b.dataset.k==accTab));
 $('bAccFn').style.opacity=accTab=='card'?1:0;
 $('bAccList').innerHTML=`<div class="al gls">${ACC.map((a,i)=>a.k!=accTab?'':`<div class="ar${a===acc?' on':''}" data-a="${i}" role="radio" aria-checked="${a===acc}" tabindex="0"><span class="ai2"><i class="ti ti-${a.ic}"></i></span><div class="n"><b>${a.name}</b><span>••${a.no} · ${a.type}</span></div><span class="bl2">৳${fmt(a.bal)}</span></div>`).join('')}</div>`}
$('bAccTabs').onclick=e=>{const b=e.target.closest('[data-k]');if(b){accTab=b.dataset.k;paintAccs()}};
const openAcc=()=>{accTab=acc?acc.k:'acc';paintAccs();B.classList.add('a')},closeAcc=()=>B.classList.remove('a');
key($('bFrom'),openAcc);
const pickAcc=el=>{acc=ACC[+el.dataset.a];paintAccs();paintFrom();check2();setTimeout(closeAcc,220)};
$('bAccList').onclick=e=>{const el=e.target.closest('[data-a]');if(el)pickAcc(el)};
$('bAccList').onkeydown=e=>{const el=e.target.closest('[data-a]');if(el&&(e.key=='Enter'||e.key==' ')){e.preventDefault();pickAcc(el)}};

// step 3: amount (fetched)
function paint3(){const C=CATS[cat];$('b3To').textContent=bi[0];$('b3Lg').innerHTML=lg(bi,' s');
 amt=billOf(bi,$('bCust').value);sur=per<1?Math.round(amt*.05):0;
 $('bApl').innerHTML=bi[0].includes('Non-metered')?'<i class="ti ti-flame"></i><div class="kv"><div><span>Appliance type</span><b>Double burner</b></div><div><span>Quantity</span><b>1</b></div></div>'
  :`<i class="ti ti-${C.ic}"></i><div class="kv"><div><span>${cat==3?'Package':'Usage'}</span><b>${cat==3?'Home 40 Mbps':Math.round(amt/7.5)+(cat==2?' kL':' units')}</b></div><div><span>Due date</span><b>10 ${PERIODS[Math.min(per+1,2)].split(' ')[0]}</b></div></div>`;
 $('bAmt').textContent='৳'+fmt(amt);$('bSur').textContent=sur?'৳'+fmt(sur):'None';$('bTot').textContent=fmt(amt+sur);$('bW').textContent=words(amt+sur)}
$('bc3').onclick=()=>{if(acc&&amt+sur>acc.bal){toast('More than your balance, pick another account');openAcc();return}go(4)};

// step 4: review
function paint4(){$('r4From').textContent=acc.name;$('r4FromS').textContent='••'+acc.no+' · '+acc.type.replace('*','');
 $('r4Lg').innerHTML=lg(bi);$('r4To').textContent=bi[0];$('r4Cat').textContent=CATS[cat].k;$('r4Cust').textContent=$('bCust').value;$('r4Per').textContent=PERIODS[per];$('r4Mob').textContent=$('bMob').value;
 $('r4Tot').textContent='৳'+fmt(amt+sur);$('r4More').classList.remove('on');$('r4Vm').setAttribute('aria-expanded','false');$('r4Vm').firstChild.textContent='View more details';
 const m=[];if($('bRm').value)m.push(`<span class="gls">Remarks<b>${$('bRm').value.replace(/</g,'')}</b></span>`);if($('bSch').classList.contains('set'))m.push('<span class="gls">Schedule<b>10th, monthly</b></span>');
 $('r4Meta').innerHTML=m.join('');$('r4Meta').style.display=m.length?'':'none'}
key($('r4Vm'),()=>{const on=$('r4More').classList.toggle('on');$('r4Vm').setAttribute('aria-expanded',on);$('r4Vm').firstChild.textContent=on?'Hide details':'View more details'});
$('bc4').onclick=()=>go('v');

// verify: OTP then swipe to pay
const cells=[...B.querySelectorAll('#bOtp b')],ring=$('bRing'),rc=$('bRc'),ht=$('bHt');let verified=false,v=0,t0=0,raf=0,back=0;
const clearOtp=()=>{$('bOtp').classList.remove('ok');cells.forEach(c=>{c.textContent='';c.classList.remove('f')})};
const label=()=>{ht.textContent=!verified?'Verify to pay':v>0&&v<1?'Keep holding…':'Hold to pay';ring.setAttribute('aria-label',`Pay ৳${fmt(amt+sur)} to ${bi?bi[0]:''}`)};
const setVerified=on=>{verified=on;$('bHold').classList.toggle('lock',!on);ring.tabIndex=on?0:-1;ring.setAttribute('aria-disabled',!on);$('bFid').style.display=on?'none':'';label()};
$('bSug').onclick=()=>{clearOtp();'461084'.split('').forEach((d,i)=>setTimeout(()=>{cells[i].textContent=d;cells[i].classList.add('f');if(i==5)setTimeout(()=>{$('bOtp').classList.add('ok');setVerified(true)},200)},i*70))};
$('bFid').onclick=()=>{toast('Verified with Face ID');setVerified(true)};
const paintRing=()=>rc.style.strokeDashoffset=264*(1-v);
const tick=now=>{const was=v;v=Math.min(1,(now-t0)/1000);paintRing();if(was==0||Math.floor(was*4)!=Math.floor(v*4))navigator.vibrate&&navigator.vibrate(8);label();
 if(v>=1){ring.classList.remove('h');navigator.vibrate&&navigator.vibrate(30);go(5);return}raf=requestAnimationFrame(tick)};
const start=()=>{if(step!='v'||!verified)return;cancelAnimationFrame(back);t0=performance.now()-v*1000;ring.classList.add('h');raf=requestAnimationFrame(tick)};
const stop=()=>{ring.classList.remove('h');cancelAnimationFrame(raf);if(v>=1)return;const s=v,b0=performance.now();
 const r=now=>{v=Math.max(0,s-(now-b0)/250);paintRing();label();if(v>0)back=requestAnimationFrame(r)};back=requestAnimationFrame(r)};
ring.addEventListener('pointerdown',e=>{ring.setPointerCapture(e.pointerId);start()});
['pointerup','pointercancel'].forEach(n=>ring.addEventListener(n,stop));
ring.addEventListener('keydown',e=>{if((e.key==' '||e.key=='Enter')&&!e.repeat){e.preventDefault();start()}});
ring.addEventListener('keyup',e=>{if(e.key==' '||e.key=='Enter')stop()});
const resetRing=()=>{cancelAnimationFrame(raf);cancelAnimationFrame(back);v=0;paintRing();label()};
let sec=119;setInterval(()=>{if(step!='v')return;sec=sec>0?sec-1:119;$('bTmr').textContent='0'+Math.floor(sec/60)+':'+String(sec%60).padStart(2,'0')},1000);
B.querySelector('.dim').onclick=()=>B.classList.contains('a')?closeAcc():B.classList.contains('i')?closeInf():go(4);

// done
const saveEl=$('d5Save');key(saveEl,()=>{saved=!saved;saveEl.classList.toggle('set',saved);saveEl.querySelector('em').textContent=saved?'Saved':'Save biller';toast(saved?'Biller saved for next time':'Biller removed')});
$('d5Done').onclick=()=>{const t='৳'+fmt(amt+sur)+' paid to '+bi[0];closeBill();setTimeout(()=>window.say&&say(t),450)};

// trail + navigation
const chip=(inner,np,to,lbl)=>`<span class="tc${np?' np':''}" data-go="${to}" role="button" tabindex="0" aria-label="${lbl}">${inner}<i class="ti ti-check"></i></span>`;
function trail(){const c=[];
 if(step>=2&&bi)c.push(chip(lg(bi,' s')+bi[0].split(' ').slice(0,2).join(' '),0,1,'Change biller'));
 if(step>=3)c.push(chip($('bCust').value,1,2,'Change bill details'));
 if(step>=4)c.push(chip('৳'+fmt(amt+sur),1,3,'Back to amount'));
 c.push(`<span class="tc now">${step==1?'Biller':step==2?'Bill details':step==3?'Amount':'Review'}</span>`);
 $('bTrail').innerHTML=c.join('');[...$('bTrail').children].forEach((el,i)=>{if(i>=shown-1)el.classList.add('pop')});shown=c.length}
const trailGo=e=>{const el=e.target.closest('[data-go]');if(el)go(+el.dataset.go)};
$('bTrail').onclick=trailGo;$('bTrail').onkeydown=e=>{if(e.key=='Enter'||e.key==' '){e.preventDefault();trailGo(e)}};
key($('bBack'),()=>{if(step==1)closeBill();else go(step=='v'?4:step-1)});

function go(n){step=n;closeAcc();closeInf();
 const cur=n=='v'?4:Math.min(n,4);['b1','b2','b3','b4'].forEach((id,i)=>{const k=i+1;$(id).className='scr'+(k<cur?' past':k>cur?' fut':'')});
 $('b5').className='dn'+(n==5?'':' fut');B.classList.toggle('v',n=='v');
 $('bBack').innerHTML=`<i class="ti ti-${n==1?'x':'arrow-left'}"></i>`;$('bBack').setAttribute('aria-label',n==1?'Close':'Back');
 if(n==2){$('b2To').textContent=bi[0];$('b2Lg').innerHTML=lg(bi,' s');paintPer();paintFrom();check2()}
 if(n==3)paint3();
 if(n==4)paint4();
 if(n=='v'){clearOtp();sec=119;resetRing();setVerified(false);
  $('bOtpHint').textContent=`Enter the code sent to 018••••••26, then hold to pay ৳${fmt(amt+sur)}.`}
 if(n==5){const now=new Date();$('d5Tot').textContent='৳'+fmt(amt+sur);$('d5To').textContent='paid to '+bi[0];
  $('d5D').textContent=now.toLocaleTimeString('en-US',{hour:'numeric',minute:'2-digit'})+' · '+now.toLocaleDateString('en-GB',{day:'2-digit',month:'short',year:'numeric'})+' · Ref NCCB'+String(Math.floor(now/1000)).slice(-8);
  $('d5From').textContent=accLabel(acc);$('d5Cust').textContent=$('bCust').value;$('d5Per').textContent=PERIODS[per];
  saved=SAVED.some(s=>CATS[s.c].billers[s.b]===bi&&s.cust==$('bCust').value);saveEl.classList.toggle('set',saved);saveEl.querySelector('em').textContent=saved?'Saved':'Save biller'}
 if(n!=5&&n!='v')trail();if(n==5)shown=0}
function resetBill(c){cat=c;bi=null;acc=null;per=1;amt=sur=0;shown=0;$('bQ').value='';$('bMob').value='01712345678';$('bRm').value='';$('bRmk').classList.remove('on');
 [['bNote','Add remarks'],['bSch','Schedule payment']].forEach(([id,t])=>{$(id).classList.remove('set');$(id).setAttribute('aria-pressed','false');$(id).querySelector('em').textContent=t});
 $('bTitle').textContent=CATS[c].k;paint1();go(1)}
function closeBill(){B.classList.remove('in');B.classList.add('gone');B.setAttribute('aria-hidden','true')}
window.openBill=k=>{const c=Math.max(0,CATS.findIndex(x=>x.k==k));B.classList.remove('gone');B.classList.add('in');B.removeAttribute('aria-hidden');resetBill(c)};
resetBill(1);
