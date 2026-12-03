const track=document.querySelector('.demo-track');
const sticky=document.querySelector('.demo-sticky');
const chapters=[...document.querySelectorAll('.demo-chapter')];
const media=matchMedia('(prefers-reduced-motion: reduce)');
let raf=0;
function render(){
 raf=0;
 if(media.matches)return;
 const top=Math.max(12,(innerHeight-sticky.offsetHeight)/2);
 sticky.style.setProperty('--sticky-top',`${top}px`);
 const distance=track.offsetHeight-sticky.offsetHeight;
 const progress=Math.max(0,Math.min(1,(top-track.getBoundingClientRect().top)/distance));
 const step=Math.min(2,Math.floor(progress*3));
 track.dataset.progress=progress.toFixed(5);
 track.dataset.step=step;
 chapters.forEach((chapter,i)=>{
  chapter.classList.toggle('current',i===step);
  chapter.setAttribute('aria-hidden',String(i!==step));
  const amount=Math.max(0,Math.min(1,(progress*3-i)/.4));
  const effect=chapter.querySelector('[data-effect]');
  effect.style.opacity=amount;
  effect.style.transform=`translateY(${(1-amount)*6}px)`;
 });
}
function schedule(){if(!raf)raf=requestAnimationFrame(render)}
function sync(){
 document.documentElement.classList.toggle('scroll-demo',!media.matches);
 document.querySelector('.demo-chapters').tabIndex=media.matches?0:-1;
 if(media.matches){
  cancelAnimationFrame(raf);raf=0;
  chapters.forEach(chapter=>{
   chapter.removeAttribute('aria-hidden');
   chapter.querySelector('[data-effect]').removeAttribute('style');
  });
 }else render();
}
window.addEventListener('scroll',schedule,{passive:true});
window.addEventListener('resize',schedule,{passive:true});
window.addEventListener('pageshow',schedule);
media.addEventListener('change',sync);
new ResizeObserver(schedule).observe(sticky);
sync();
