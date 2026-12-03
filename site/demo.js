const track = document.querySelector('.story-track');
const story = track.querySelector('.story');
const cells = [...track.querySelectorAll('.story-cell')];
const steps = [...track.querySelectorAll('.story-steps li')];
const media = matchMedia('(prefers-reduced-motion: reduce)');
const clamp = value => Math.max(0, Math.min(1, value));
let frame = 0;
function render() {
  frame = 0;
  if (media.matches) return;
  const top = Math.max(16, (innerHeight - story.offsetHeight) / 2);
  story.style.setProperty('--story-top', `${top}px`);
  const progress = clamp((top - track.getBoundingClientRect().top) / (track.offsetHeight - story.offsetHeight));
  const step = Math.min(2, Math.floor(progress * 3));
  track.dataset.progress = progress.toFixed(5);
  track.dataset.step = step;
  story.style.setProperty('--progress', progress);
  cells.forEach((cell, i) => {
    cell.classList.toggle('current', i === step);
    cell.setAttribute('aria-hidden', String(i !== step));
    cell.style.setProperty('--arrival', clamp((progress * 3 - i) * 2));
    if (i === step) steps[i].setAttribute('aria-current', 'step');
    else steps[i].removeAttribute('aria-current');
  });
}
function schedule() {
  if (!frame) frame = requestAnimationFrame(render);
}
function sync() {
  document.documentElement.classList.toggle('scroll-demo', !media.matches);
  if (media.matches) {
    cells.forEach(cell => {
      cell.removeAttribute('aria-hidden');
      cell.removeAttribute('style');
    });
  } else render();
}
addEventListener('scroll', schedule, { passive: true });
addEventListener('resize', schedule, { passive: true });
addEventListener('pageshow', schedule);
media.addEventListener('change', sync);
new ResizeObserver(schedule).observe(story);
sync();
