const track = document.querySelector('.story-track');
const story = track.querySelector('.story');
const steps = [...track.querySelectorAll('.story-steps li')];
const media = matchMedia('(prefers-reduced-motion: reduce)');
const clamp = value => Math.max(0, Math.min(1, value));
function ease(progress, start, end) {
  const t = clamp((progress - start) / (end - start));
  return t * t * (3 - 2 * t);
}
let frame = 0;
function render() {
  frame = 0;
  if (media.matches) return;
  const top = Math.max(16, (innerHeight - story.offsetHeight) / 2);
  story.style.setProperty('--story-top', `${top}px`);
  const progress = clamp((top - track.getBoundingClientRect().top) / (track.offsetHeight - story.offsetHeight));
  const handoff = ease(progress, .10, .40);
  const approve = ease(progress, .72, .98);
  track.dataset.progress = progress.toFixed(5);
  story.style.setProperty('--progress', progress);
  story.style.setProperty('--handoff', handoff);
  story.style.setProperty('--approve', approve);
  story.style.setProperty('--stored', ease(progress, .48, .62));
  story.style.setProperty('--connection', ease(progress, .56, .72));
  story.style.setProperty('--reference-visible', ease(progress, .62, .80));
  story.style.setProperty('--file-ready', ease(progress, .45, .85));
  story.style.setProperty('--copy-press', ease(progress, 0, .10) - ease(progress, .14, .24));
  story.style.setProperty('--paste-press', ease(progress, .20, .32) - ease(progress, .36, .46));
  story.style.setProperty('--save-press', ease(progress, .38, .50) - ease(progress, .54, .66));
  story.style.setProperty('--cursor', ease(progress, .28, .44));
  story.style.setProperty('--touch-press', ease(progress, .72, .84) - ease(progress, .88, 1));
  story.style.setProperty('--dialog', ease(progress, .02, .44));
  story.style.setProperty('--pasted', ease(progress, .22, .40));
  const emphasis = [1 - handoff, handoff - approve, approve];
  steps.forEach((step, i) => {
    step.style.setProperty('--emphasis', emphasis[i]);
    if (emphasis[i] >= .5) step.setAttribute('aria-current', 'step');
    else step.removeAttribute('aria-current');
  });
}
function schedule() {
  if (!frame) frame = requestAnimationFrame(render);
}
function sync() {
  document.documentElement.classList.toggle('scroll-demo', !media.matches);
  if (!media.matches) render();
}
addEventListener('scroll', schedule, { passive: true });
addEventListener('resize', schedule, { passive: true });
addEventListener('pageshow', schedule);
media.addEventListener('change', sync);
new ResizeObserver(schedule).observe(story);
sync();
