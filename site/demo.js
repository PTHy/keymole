const scene=document.querySelector('.scene');
const pause=document.querySelector('#pause');
const steps=[...document.querySelectorAll('[data-go]')];
const cursor=document.querySelector('.cursor');
const lines=[...document.querySelectorAll('.term-line')];
const transcript=document.querySelector('.transcript');
const viewport=document.querySelector('.terminal-viewport');
const media=matchMedia('(prefers-reduced-motion: reduce)');
const english=document.documentElement.lang==='en';
const words=english?{pause:'Pause',play:'Play',replay:'Replay',done:'.env filled with the real value',auth:'Authenticating',wait:'Waiting for authentication'}:{pause:'일시정지',play:'재생',replay:'다시 보기',done:'.env에 실제 값 대치 완료',auth:'인증 확인 중',wait:'인증 대기 중'};
let hovered=false,focused=false,complete=false;
let explicitPlayback=false;
let elapsed=0,last=0,paused=false,visible=true,raf=0,currentTarget='',currentLine=-1;
function point(target){
 if(target===currentTarget)return;
 currentTarget=target;
 const a=scene.querySelector(target).getBoundingClientRect(),b=scene.getBoundingClientRect();
 cursor.style.transform=`translate(${a.left-b.left+a.width*.8-10}px,${a.top-b.top+a.height*.65-7}px)`;
}
function render(){
 const t=elapsed,step=t<3300?0:t<6600?1:2;
 scene.dataset.step=step;
 scene.dataset.panel=t<3900?'input':t>=7100&&t<11800?'approve':'none';
 scene.dataset.mark=t<900?'empty':t<1500?'focus':t<3300?'paste':t<4200?'save':t<7100?'handoff':t<8800?'approve':t<11800?'done':t<12900?'close':'reset';
 for(const [name,on] of Object.entries({filled:t>=1500,pasting:t>=1500&&t<2300,clicking:t>=900&&t<1200,saving:t>=3300&&t<3900,finished:t>=8800,'handoff-returned':t>=4200,authenticating:t>=8200&&t<8800,'cursor-wait':t<350}))scene.classList.toggle(name,on);
 steps.forEach((button,i)=>{if(i===step)button.setAttribute('aria-current','step');else button.removeAttribute('aria-current')});
 let shown=-1;
 lines.forEach((line,i)=>{const active=t>=Number(line.dataset.at);line.classList.toggle('shown',active);if(active)shown=i});
 if(shown!==currentLine){currentLine=shown;const line=lines[shown];const bottom=line?line.offsetTop+line.offsetHeight:0;transcript.style.transform=`translateY(-${Math.max(7,bottom-viewport.clientHeight+12)}px)`}
 document.querySelector('.done').textContent=t>=8800?words.done:t>=8200?words.auth:words.wait;
 const glyph=['◐','◓','◑','◒'][Math.floor(t/160)%4];
 document.querySelectorAll('.spinner').forEach(el=>el.textContent=glyph);
 document.querySelectorAll('.block-caret,.input-caret').forEach(el=>el.style.opacity=Math.floor(t/500)%2?'0':'1');
 if(t>=350&&t<3300)point('.paste .secret');else if(t<3900)point('.paste .save');
}
function tick(now){
 if(last)elapsed+=Math.min(now-last,100);last=now;
 if(elapsed>=12000){elapsed=12000;complete=true;scene.classList.add('complete');render();sync();return}
 render();raf=requestAnimationFrame(tick);
}
function sync(){
 cancelAnimationFrame(raf);last=0;
 const moving=!media.matches;
 document.body.classList.toggle('motion',moving);pause.hidden=!moving;
 steps.forEach(button=>button.disabled=!moving);
 pause.textContent=complete?words.replay:paused?words.play:words.pause;
 pause.setAttribute('aria-pressed',String(paused));
 if(moving&&!paused&&!complete&&(explicitPlayback||(!hovered&&!focused))&&visible&&!document.hidden)raf=requestAnimationFrame(tick);
}
pause.addEventListener('click',()=>{if(complete){elapsed=0;complete=false;paused=false;currentTarget='';currentLine=-1;scene.classList.remove('complete');scene.classList.add('restart-cut');render();requestAnimationFrame(()=>requestAnimationFrame(()=>scene.classList.remove('restart-cut')))}else paused=!paused;explicitPlayback=!paused;sync()});
const demo=document.querySelector('.demo');
demo.addEventListener('pointerenter',event=>{if(event.pointerType==='mouse'){hovered=true;explicitPlayback=false;sync()}});
demo.addEventListener('pointerleave',()=>{hovered=false;sync()});
demo.addEventListener('focusin',event=>{if(!demo.contains(event.relatedTarget)){focused=true;explicitPlayback=false;sync()}});
demo.addEventListener('focusout',event=>{if(!demo.contains(event.relatedTarget)){focused=false;sync()}});
steps.forEach(button=>button.addEventListener('click',()=>{complete=false;scene.classList.remove('complete');elapsed=[0,3500,9700][Number(button.dataset.go)];paused=true;explicitPlayback=false;currentTarget='';currentLine=-1;render();sync()}));
document.addEventListener('visibilitychange',sync);
media.addEventListener('change',()=>{elapsed=0;complete=false;explicitPlayback=false;scene.classList.remove('complete');currentLine=-1;sync();render()});
window.addEventListener('resize',()=>{currentTarget='';currentLine=-1;render()});
new IntersectionObserver(entries=>{visible=entries[0].isIntersecting;sync()},{threshold:.1}).observe(scene);
const reveal=new IntersectionObserver(entries=>entries.forEach(entry=>{
 if(entry.isIntersecting){if(!media.matches)entry.target.animate([{transform:'translateY(38px)',opacity:.4},{transform:'translateY(0)',opacity:1}],{duration:650,easing:'cubic-bezier(.16,1,.3,1)'});reveal.unobserve(entry.target)}
}),{threshold:.15});
document.querySelectorAll('.safety,.install').forEach(el=>reveal.observe(el));
sync();render();
