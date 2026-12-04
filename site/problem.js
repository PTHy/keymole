(() => {
 const map = document.querySelector('.problem-map');
 const reduced = matchMedia('(prefers-reduced-motion: reduce)');
 const chips = [...map.querySelectorAll('.problem-exposed')];
 const observer = new IntersectionObserver(entries => {
   if (!entries.some(entry => entry.isIntersecting)) return;
   observer.disconnect();
   if (reduced.matches) return;
   chips.forEach((chip, index) => chip.animate([
     { transform: 'translateX(-28px)', opacity: .35 },
     { transform: 'translateX(0)', opacity: 1 }
   ], { duration: 650, delay: index * 100, easing: 'cubic-bezier(.16,1,.3,1)', fill: 'backwards' }));
 }, { threshold: .25 });
 observer.observe(map);
 reduced.addEventListener('change', () => {
   if (reduced.matches) chips.forEach(chip => chip.getAnimations().forEach(animation => animation.cancel()));
 });
})();
