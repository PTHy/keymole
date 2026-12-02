const scene=document.querySelector('.scene');
const track=document.querySelector('.demo-track');
const sticky=document.querySelector('.demo-sticky');
const steps=[...document.querySelectorAll('.step')];
const cursor=document.querySelector('.cursor');
const lines=[...document.querySelectorAll('.term-line')];
const media=matchMedia('(prefers-reduced-motion: reduce)');
const english=document.documentElement.lang==='en';
const words=english?{done:'.env filled with the real value',auth:'Authenticating',wait:'Waiting for authentication'}:{done:'.env에 실제 값 대치 완료',auth:'인증 확인 중',wait:'인증 대기 중'};
const clamp=n=>Math.max(0,Math.min(1,n));
const phase=(t,start,end)=>clamp((t-start)/(end-start));
const ease=n=>n*n*(3-2*n);
let raf=0;
function target(selector){
 const a=scene.querySelector(selector).getBoundingClientRect(),b=scene.getBoundingClientRect();
 return {x:a.left-b.left+a.width*.8-10,y:a.top-b.top+a.height*.65-7};
}
function surface(el,amount){
 el.style.visibility=amount>0?'visible':'hidden';
 el.style.opacity=amount;
 el.style.transform=`translateY(${(1-amount)*12}px) scale(${.98+amount*.02})`;
}
function render(){
 raf=0;
 if(media.matches)return;
 const top=Math.min((innerHeight-sticky.offsetHeight)/2,innerHeight-sticky.offsetHeight-12);
 sticky.style.setProperty('--sticky-top',`${top}px`);
 const distance=track.offsetHeight-sticky.offsetHeight;
 const progress=clamp((top-track.getBoundingClientRect().top)/distance);
 const t=progress*11000,step=t<3300?0:t<6600?1:2;
 sticky.style.setProperty('--progress',progress);
 scene.dataset.step=step;
 scene.dataset.progress=progress.toFixed(5);
 scene.dataset.panel=t<6500?'input':t>=6900?'approve':'none';
 for(const [name,on] of Object.entries({filled:t>=1500,pasting:t>=1500&&t<2300,clicking:t>=900&&t<1200,saving:t>=3300&&t<3900,finished:t>=8800,authenticating:t>=8200&&t<8800}))scene.classList.toggle(name,on);
 steps.forEach((el,i)=>{if(i===step)el.setAttribute('aria-current','step');else el.removeAttribute('aria-current')});
 lines.forEach(line=>{
 const amount=phase(t,Number(line.dataset.at),Number(line.dataset.at)+300);
 line.classList.toggle('shown',amount>0||Number(line.dataset.at)===0);
 line.style.opacity=Number(line.dataset.at)===0?1:amount;
 line.style.transform=`translateY(${(1-amount)*6}px)`;
 });
 let offset=0;
 const viewport=document.querySelector('.terminal-viewport');
 lines.forEach(line=>{const at=Number(line.dataset.at),next=Math.max(0,line.offsetTop+line.offsetHeight-viewport.clientHeight+12);offset+=(Math.max(offset,next)-offset)*ease(phase(t,at,at+300))});
 document.querySelector('.transcript').style.transform=`translateY(-${offset}px)`;
 document.querySelector('.masked').textContent='•'.repeat(Math.ceil(phase(t,1500,2200)*16));
 document.querySelector('.save').textContent=t>=4200?(english?'Saved':'저장됨'):(english?'Save':'저장');
 document.querySelector('.done').textContent=t>=8800?words.done:t>=8200?words.auth:words.wait;
 surface(document.querySelector('.paste'),1-ease(phase(t,6200,6500)));
 surface(document.querySelector('.approve'),ease(phase(t,6900,7300)));
 const from=target('.paste .secret'),to=target('.paste .save'),travel=ease(phase(t,2500,3200));
 cursor.style.transform=`translate(${from.x+(to.x-from.x)*travel}px,${from.y+(to.y-from.y)*travel}px) scale(${1-.12*phase(t,3300,3450)*(1-phase(t,3450,3600))})`;
 cursor.style.opacity=phase(t,350,650)*(1-phase(t,3600,3900));
 const token=document.querySelector('.reference-flight');
 const bounds=scene.getBoundingClientRect();
 const source=document.querySelector('.reference-source .reference-token').getBoundingClientRect();
 const destination=document.querySelector('.reference-destination').getBoundingClientRect();
 const flight=ease(phase(t,4500,5700));
 const x=source.left+(destination.left-source.left)*flight-bounds.left;
 const y=source.top+(destination.top-source.top)*flight-bounds.top;
 token.style.transform=`translate(${x}px,${y}px)`;
 token.style.opacity=phase(t,4200,4350);
}
function schedule(){if(!raf)raf=requestAnimationFrame(render)}
function sync(){
 document.documentElement.classList.toggle('scroll-demo',!media.matches);
 if(media.matches){
  cancelAnimationFrame(raf);raf=0;
  steps.forEach(el=>el.removeAttribute('aria-current'));
  document.querySelectorAll('.term-line,.frame,.cursor,.reference-flight,.transcript').forEach(el=>{
   for(const property of ['opacity','transform','visibility'])el.style.removeProperty(property);
  });
  scene.classList.remove('filled','pasting','clicking','saving','finished','authenticating');
  sticky.style.removeProperty('--progress');
 }
 else schedule();
}
window.addEventListener('scroll',schedule,{passive:true});
window.addEventListener('resize',schedule,{passive:true});
window.addEventListener('pageshow',schedule);
window.addEventListener('hashchange',schedule);
media.addEventListener('change',sync);
new ResizeObserver(schedule).observe(sticky);
sync();
