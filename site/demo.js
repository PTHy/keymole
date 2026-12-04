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
  const handoff = ease(progress, .26, .46);
  const approve = ease(progress, .72, .98);
  track.dataset.progress = progress.toFixed(5);
  story.style.setProperty('--progress', progress);
  story.style.setProperty('--handoff', handoff);
  story.style.setProperty('--approve', approve);
  story.style.setProperty('--caption-save', 1 - ease(progress, .20, .30));
  story.style.setProperty('--caption-paste', ease(progress, .30, .40) * (1 - ease(progress, .70, .80)));
  story.style.setProperty('--caption-approve', ease(progress, .80, .90));
  story.style.setProperty('--mode-save', 1 - ease(progress, .24, .29));
  story.style.setProperty('--mode-copy', ease(progress, .29, .34));
  story.style.setProperty('--secret', ease(progress, 0, .18));
  story.style.setProperty('--stored', ease(progress, .20, .34));
  story.style.setProperty('--copy-ready', ease(progress, .24, .42));
  story.style.setProperty('--chat-pasted', ease(progress, .44, .66));
  story.style.setProperty('--file-ready', ease(progress, .60, .82));
  const savePress = ease(progress, .12, .22) - ease(progress, .25, .35);
  const saveCursor = ease(progress, .06, .20) - ease(progress, .30, .44);
  const copyPress = ease(progress, .30, .42) - ease(progress, .46, .58);
  const copyCursor = ease(progress, .26, .40) - ease(progress, .50, .64);
  story.style.setProperty('--control-press', Math.max(savePress, copyPress));
  story.style.setProperty('--control-cursor', Math.max(saveCursor, copyCursor));
  story.style.setProperty('--chat-press', ease(progress, .44, .54) - ease(progress, .58, .70));
  story.style.setProperty('--touch-press', ease(progress, .72, .84) - ease(progress, .88, 1));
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
