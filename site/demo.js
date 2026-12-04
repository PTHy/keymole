const track = document.querySelector('.story-track');
const story = track.querySelector('.story');
const steps = [...track.querySelectorAll('.story-steps li')];
const media = matchMedia('(prefers-reduced-motion: reduce)');
const clamp = value => Math.max(0, Math.min(1, value));
function ease(progress, start, end) {
  const t = clamp((progress - start) / (end - start));
  return t * t * (3 - 2 * t);
}
function settledSwap(container) {
  const items = [...container.children];
  let shown = 0;
  let target = 0;
  let generation = 0;
  let running = false;
  const show = index => {
    items.forEach((item, i) => { item.hidden = i !== index; });
    shown = index;
    container.dataset.state = index;
  };
  show(0);
  return function select(index, immediate = false) {
    target = index;
    if (immediate) {
      generation++;
      container.getAnimations().forEach(animation => animation.cancel());
      running = false;
      show(index);
      return;
    }
    if (running || shown === target) return;
    running = true;
    const current = generation;
    const fade = async (from, to, duration) => {
      const animation = container.animate([{ opacity: from }, { opacity: to }], {
        duration, easing: 'ease-in-out', fill: 'forwards'
      });
      await animation.finished;
      animation.cancel();
    };
    (async () => {
      while (shown !== target && current === generation) {
        await fade(1, 0, 80);
        if (current !== generation) return;
        show(target);
        await fade(0, 1, 120);
      }
    })().catch(() => {}).finally(() => {
      if (current === generation) running = false;
    });
  };
}
const selectCaption = settledSwap(story.querySelector('.motion-caption'));
const selectAction = settledSwap(story.querySelector('.story-live .flow-action-label'));
const selectValue = settledSwap(story.querySelector('.story-live .flow-value'));
let frame = 0;
function render() {
  frame = 0;
  if (media.matches) return;
  const top = Math.max(16, (innerHeight - story.offsetHeight) / 2);
  story.style.setProperty('--story-top', `${top}px`);
  const progress = clamp((top - track.getBoundingClientRect().top) / (track.offsetHeight - story.offsetHeight));
  const handoff = ease(progress, .28, .48);
  const approve = ease(progress, .72, .94);
  const copied = ease(progress, .40, .46);
  track.dataset.progress = progress.toFixed(5);
  story.style.setProperty('--progress', progress);
  story.style.setProperty('--handoff', handoff);
  story.style.setProperty('--approve', approve);
  selectCaption(progress < .32 ? 0 : progress < .74 ? 1 : 2);
  selectAction(progress < .24 ? 0 : progress < .43 ? 1 : 2);
  selectValue(progress < .94 ? 0 : 1);
  story.style.setProperty('--mode-save', 1 - ease(progress, .20, .24));
  story.style.setProperty('--mode-copy', ease(progress, .24, .30) * (1 - copied));
  story.style.setProperty('--copied', copied);
  story.style.setProperty('--secret', 1);
  story.style.setProperty('--stored', ease(progress, .12, .24));
  story.style.setProperty('--copy-ready', ease(progress, .24, .32));
  story.style.setProperty('--chat-active', ease(progress, .20, .62));
  story.style.setProperty('--paste-ready', ease(progress, .46, .54));
  story.style.setProperty('--chat-pasted', ease(progress, .50, .62));
  story.style.setProperty('--file-active', ease(progress, .42, .86));
  story.style.setProperty('--file-ready', ease(progress, .58, .66));
  story.style.setProperty('--request', ease(progress, .64, .72));
  story.style.setProperty('--auth', ease(progress, .76, .82));
  const savePress = ease(progress, .04, .10) - ease(progress, .12, .20);
  const saveCursor = ease(progress, 0, .08) - ease(progress, .16, .24);
  const copyPress = ease(progress, .32, .38) - ease(progress, .40, .46);
  const copyCursor = ease(progress, .26, .34) - ease(progress, .44, .52);
  story.style.setProperty('--control-press', Math.max(savePress, copyPress));
  story.style.setProperty('--control-cursor', Math.max(saveCursor, copyCursor));
  story.style.setProperty('--chat-press', ease(progress, .48, .54) - ease(progress, .58, .64));
  story.style.setProperty('--touch-press', ease(progress, .84, .90) - ease(progress, .92, .98));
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
  if (media.matches) {
    selectCaption(0, true);
    selectAction(0, true);
    selectValue(0, true);
  } else render();
}
addEventListener('scroll', schedule, { passive: true });
addEventListener('resize', schedule, { passive: true });
addEventListener('pageshow', schedule);
media.addEventListener('change', sync);
new ResizeObserver(schedule).observe(story);
sync();
