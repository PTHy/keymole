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
  const handoff = ease(progress, .23, .43);
  const approve = ease(progress, .56, .76);
  track.dataset.progress = progress.toFixed(5);
  story.style.setProperty('--progress', progress);
  story.style.setProperty('--handoff', handoff);
  story.style.setProperty('--approve', approve);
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
