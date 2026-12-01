(() => {
  if (!('IntersectionObserver' in window) || !Element.prototype.animate) return;
  const preference = matchMedia('(prefers-reduced-motion: reduce)');
  const hero = document.querySelector('.hero');
  const pending = new Map();
  const active = new Set();
  const loops = [];
  let revealObserver;
  let heroObserver;
  let ambient;
  let heroVisible = false;
  let sequencePlayed = false;
  let stopped = false;

  const stop = () => {
    stopped = true;
    revealObserver?.disconnect();
    heroObserver?.disconnect();
    pending.forEach(animation => animation.cancel());
    active.forEach(animation => animation.cancel());
    loops.forEach(animation => animation.cancel());
    pending.clear();
    active.clear();
    ambient?.remove();
  };
  const track = animation => {
    active.add(animation);
    animation.onfinish = () => {
      active.delete(animation);
      animation.cancel();
    };
    return animation;
  };
  const sync = () => {
    const playing = heroVisible && !document.hidden && !stopped;
    loops.forEach(animation => playing ? animation.play() : animation.pause());
    if (playing && !sequencePlayed) {
      sequencePlayed = true;
      hero.querySelectorAll('.ticket > div').forEach((item, index) => {
        track(item.animate([
          { transform: 'translateY(0)' },
          { transform: 'translateY(-4px)', offset: .45 },
          { transform: 'translateY(0)' }
        ], { duration: 600, delay: index * 160, easing: 'cubic-bezier(.16,1,.3,1)' }));
      });
    }
  };
  if (preference.matches) return;
  try {
    revealObserver = new IntersectionObserver(entries => {
      try {
        const entering = entries.filter(entry => entry.isIntersecting);
        entering.forEach((entry, index) => {
          const animation = pending.get(entry.target);
          if (!animation) return;
          pending.delete(entry.target);
          revealObserver.unobserve(entry.target);
          animation.effect.updateTiming({ delay: Math.min(index * 70, 140) });
          track(animation).play();
        });
      } catch { stop(); }
    }, { threshold: 0, rootMargin: '0px 0px 40px 0px' });

    document.querySelectorAll('.section h2, .workflow li, .security article, #install > div').forEach(element => {
      if (element.getBoundingClientRect().top <= innerHeight + 40) return;
      const animation = element.animate([
        { opacity: 0, transform: 'translateY(12px)' },
        { opacity: 1, transform: 'translateY(0)' }
      ], { duration: 520, easing: 'cubic-bezier(.16,1,.3,1)', fill: 'both' });
      animation.pause();
      animation.currentTime = 0;
      pending.set(element, animation);
      revealObserver.observe(element);
    });

    ambient = document.createElement('div');
    ambient.className = 'motion-ambient';
    ambient.setAttribute('aria-hidden', 'true');
    ambient.innerHTML = '<span class="reference">km_…</span><span class="key"></span>';
    hero.append(ambient);
    ambient.querySelectorAll('span').forEach((element, index) => {
      const animation = element.animate([
        { transform: 'translate(0, 0) rotate(-4deg)' },
        { transform: 'translate(-12px, 8px) rotate(2deg)' },
        { transform: 'translate(5px, -6px) rotate(-2deg)' },
        { transform: 'translate(0, 0) rotate(-4deg)' }
      ], { duration: 18000 + index * 6000, iterations: Infinity, easing: 'ease-in-out' });
      animation.pause();
      loops.push(animation);
    });
    heroObserver = new IntersectionObserver(entries => {
      try {
        heroVisible = entries[0].isIntersecting;
        sync();
      } catch { stop(); }
    });
    heroObserver.observe(hero);
    document.addEventListener('visibilitychange', () => {
      try { sync(); } catch { stop(); }
    });
    document.addEventListener('focusin', event => {
      active.forEach(animation => {
        if (animation.effect.target.contains(event.target)) {
          animation.cancel();
          active.delete(animation);
        }
      });
      pending.forEach((animation, element) => {
        if (element.contains(event.target)) {
          animation.cancel();
          pending.delete(element);
          revealObserver.unobserve(element);
        }
      });
    });
    preference.addEventListener('change', event => { if (event.matches) stop(); });
    window.addEventListener('pagehide', stop, { once: true });
  } catch { stop(); }
})();
