(() => {
  if (!('IntersectionObserver' in window) || !Element.prototype.animate) return;
  const preference = matchMedia('(prefers-reduced-motion: reduce)');
  const compact = matchMedia('(max-width: 720px)');
  const hero = document.querySelector('.hero');
  const toggle = document.getElementById('motion-toggle');
  const korean = document.documentElement.lang === 'ko';
  let userPaused = false;
  const pending = new Map();
  const active = new Set();
  const loops = [];
  let revealObserver;
  let heroObserver;
  let ambient;
  let heroVisible = false;
  let stopped = false;

  const stop = () => {
    stopped = true;
    toggle.hidden = true;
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
    if (stopped || preference.matches) return;
    ambient.querySelectorAll('span').forEach((element, index) => {
      if (loops.some(animation => animation.effect.target === element)) return;
      if (compact.matches) return;
      const animation = element.animate([
        { transform: 'translate(0, 0) rotate(-4deg)' },
        { transform: 'translate(-40px, 24px) rotate(8deg)' },
        { transform: 'translate(18px, -16px) rotate(-6deg)' },
        { transform: 'translate(0, 0) rotate(-4deg)' }
      ], { duration: 9000 + index * 2000, iterations: Infinity, easing: 'ease-in-out' });
      animation.pause();
      loops.push(animation);
    });
    const playing = heroVisible && !document.hidden && !stopped && !userPaused;
    loops.forEach(animation => {
      const obscured = compact.matches && ambient.contains(animation.effect.target);
      playing && !obscured ? animation.play() : animation.pause();
    });

  };
  if (preference.matches) return;
  try {
    revealObserver = new IntersectionObserver(entries => {
      try {
        const entering = entries.filter(entry => entry.isIntersecting);
        const sections = new Map();
        entering.forEach(entry => {
          const animation = pending.get(entry.target);
          if (!animation) return;
          pending.delete(entry.target);
          revealObserver.unobserve(entry.target);
          const section = entry.target.closest('.section');
          const index = sections.get(section) || 0;
          sections.set(section, index + 1);
          animation.effect.updateTiming({ delay: Math.min(index * 120, 360) });
          track(animation).play();
        });
      } catch { stop(); }
    }, { threshold: 0, rootMargin: '0px 0px 40px 0px' });

    document.querySelectorAll('.workflow li, .workflow > div > p, .example > div > :not(h2), .security > div > p, .security article, #install > div, .updates > div').forEach(element => {
      if (element.getBoundingClientRect().top <= innerHeight + 40) return;
      const interactive = 'a, button, input, select, textarea, summary, [tabindex]';
      const frames = element.matches(interactive) || element.querySelector(interactive)
        ? [{ opacity: 0 }, { opacity: 1 }]
        : [{ opacity: 0, transform: 'translateY(40px)' }, { opacity: 1, transform: 'translateY(0)' }];
      const animation = element.animate(frames, { duration: 720, easing: 'cubic-bezier(.16,1,.3,1)', fill: 'both' });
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
    hero.querySelectorAll('.ticket > *').forEach((item, index) => {
      const animation = item.animate([
        { transform: 'translateY(0) scale(1)', offset: 0 },
        { transform: 'translateY(-10px) scale(1.12)', offset: .1 },
        { transform: 'translateY(0) scale(1)', offset: .22 },
        { transform: 'translateY(0) scale(1)', offset: 1 }
      ], { duration: 4800, delay: index * 240, iterations: Infinity, easing: 'cubic-bezier(.16,1,.3,1)' });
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
    compact.addEventListener('change', () => {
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
    toggle.addEventListener('click', () => {
      userPaused = !userPaused;
      toggle.textContent = userPaused
        ? (korean ? '모션 다시 재생' : 'Resume motion')
        : (korean ? '모션 일시정지' : 'Pause motion');
      try { sync(); } catch { stop(); }
    });
    toggle.hidden = false;
    preference.addEventListener('change', event => { if (event.matches) stop(); });
    window.addEventListener('pagehide', stop, { once: true });
  } catch { stop(); }
})();
