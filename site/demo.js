const track = document.querySelector('.story-track');
const story = track.querySelector('.story');
const steps = [...track.querySelectorAll('.story-steps li')];
const key = track.querySelector('.motion-key');
const reference = track.querySelector('.motion-reference');
const chip = reference.querySelector('.token');
const local = track.querySelector('.motion-local');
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
  story.style.setProperty('--reference-label', ease(progress, .64, .82));
  const source = key.getBoundingClientRect();
  const target = reference.getBoundingClientRect();
  const origin = local.getBoundingClientRect();
  const distance = parseFloat(getComputedStyle(key).getPropertyValue('--key-distance'));
  story.style.setProperty('--reference-label-shift', `${chip.offsetWidth - 44}px`);
  story.style.setProperty('--reference-x', `${source.right - chip.offsetWidth - target.left - chip.offsetLeft}px`);
  story.style.setProperty('--reference-y', `${origin.top + key.offsetTop + distance - target.top}px`);
  track.dataset.progress = progress.toFixed(5);
  story.style.setProperty('--progress', progress);
  story.style.setProperty('--handoff', handoff);
  story.style.setProperty('--approve', approve);
  story.style.setProperty('--reference-travel', ease(progress, .38, .70));
  story.style.setProperty('--reference-visible', ease(progress, .34, .66));
  story.style.setProperty('--file-ready', ease(progress, .36, .76));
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
