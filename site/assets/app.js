(() => {
  'use strict';

  // ── Analytics (InsightFlare, fails silently if blocked) ──
  const pendingEvents = [];
  function track(name, props) {
    if (!name) return;
    const payload = props && typeof props === 'object' ? props : {};
    try {
      const api = window.insightflare;
      if (api && typeof api.track === 'function') {
        api.track(name, payload);
        return;
      }
      if (pendingEvents.length < 20) pendingEvents.push([name, payload]);
    } catch {}
  }

  function flushPendingEvents() {
    try {
      const api = window.insightflare;
      if (!api || typeof api.track !== 'function' || !pendingEvents.length) return;
      while (pendingEvents.length) {
        const [name, payload] = pendingEvents.shift();
        api.track(name, payload);
      }
    } catch {}
  }

  window.addEventListener('load', () => {
    flushPendingEvents();
    if (pendingEvents.length) setTimeout(flushPendingEvents, 800);
  });

  document.addEventListener('click', (e) => {
    const el = e.target.closest?.('[data-track]');
    if (!el) return;
    const name = el.getAttribute('data-track');
    const props = {};
    for (const [k, v] of Object.entries(el.dataset)) {
      if (k.startsWith('track') && k.length > 5 && v !== '') {
        const propKey = k[5].toLowerCase() + k.slice(6);
        props[propKey] = v;
      }
    }
    track(name, props);
  }, { capture: true, passive: true });

  const schemeMeta = document.querySelector('meta[name="color-scheme"]');
  const themeBtn = document.getElementById('theme-toggle');
  const darkQuery = window.matchMedia('(prefers-color-scheme: dark)');
  const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)');

  function currentScheme() {
    const content = schemeMeta?.content || 'light dark';
    if (content === 'dark' || content === 'light') return content;
    return darkQuery.matches ? 'dark' : 'light';
  }

  function applyScheme(value) {
    if (!schemeMeta) return;
    schemeMeta.content = value === 'light' || value === 'dark' ? value : 'light dark';
  }

  themeBtn?.addEventListener('click', () => {
    const target = currentScheme() === 'dark' ? 'light' : 'dark';
    const system = darkQuery.matches ? 'dark' : 'light';
    try {
      if (target === system) {
        localStorage.removeItem('color-scheme');
        applyScheme('light dark');
      } else {
        localStorage.setItem('color-scheme', target);
        applyScheme(target);
      }
    } catch {
      applyScheme(target === system ? 'light dark' : target);
    }
    track('theme_toggle', { theme: target });
  });

  window.addEventListener('storage', (e) => {
    if (e.key === 'color-scheme') applyScheme(e.newValue);
  });

  // ── Toast & SHA256 copy ──
  const toastEl = document.getElementById('toast');
  let toastTimer = null;
  function showToast(msg) {
    if (!toastEl) return;
    toastEl.textContent = msg;
    toastEl.classList.add('is-show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toastEl.classList.remove('is-show'), 1800);
  }

  document.querySelectorAll('.sha-link[data-copy]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      const sha = btn.getAttribute('data-copy') || '';
      if (!sha) return;
      const meta = {
        abi: btn.getAttribute('data-abi') || 'unknown',
        version: btn.getAttribute('data-version') || '',
      };
      try {
        await navigator.clipboard.writeText(sha);
        showToast('已复制 SHA256');
        track('copy_sha256', { ...meta, ok: true });
      } catch {
        showToast('复制失败');
        track('copy_sha256', { ...meta, ok: false });
      }
    });
  });

  // ── Storyboard Step Control ──
  const storySection = document.getElementById('story');
  const slides = Array.from(document.querySelectorAll('.story-slide'));
  const screens = Array.from(document.querySelectorAll('.story-device .screen'));
  const dots = Array.from(document.querySelectorAll('.story-dot'));
  let activeStep = 0;

  function setStep(idx) {
    const clamped = Math.max(0, Math.min(slides.length - 1, idx));
    if (clamped === activeStep) return;
    activeStep = clamped;
    slides.forEach((el, i) => {
      el.classList.toggle('is-on', i === clamped);
      el.classList.toggle('is-past', i < clamped);
    });
    screens.forEach((el, i) => {
      el.classList.toggle('is-on', i === clamped);
    });
    dots.forEach((el, i) => {
      const on = i === clamped;
      el.classList.toggle('is-on', on);
      el.setAttribute('aria-selected', String(on));
    });
  }

  const desktopQuery = window.matchMedia('(min-width: 861px)');
  dots.forEach((btn) => {
    btn.addEventListener('click', () => {
      const idx = Number(btn.dataset.step || 0);
      if (desktopQuery.matches && storySection) {
        const scrollable = storySection.offsetHeight - window.innerHeight;
        const targetTop =
          storySection.offsetTop + (idx / Math.max(1, slides.length - 1)) * scrollable * 0.96;
        window.scrollTo({ top: targetTop, behavior: reduceMotion.matches ? 'auto' : 'smooth' });
      }
      setStep(idx);
      const label = btn.querySelector('.dot-label')?.textContent?.trim() || String(idx);
      track('story_switch', { step: label, method: 'tab' });
    });
  });

  // Smooth anchor jumps only on deliberate click (keeps native touch momentum crisp)
  document.querySelectorAll('a[href^="#"]').forEach((link) => {
    link.addEventListener('click', (e) => {
      const id = link.getAttribute('href');
      if (!id || id === '#') return;
      const target = document.querySelector(id);
      if (!target) return;
      e.preventDefault();
      target.scrollIntoView({ behavior: reduceMotion.matches ? 'auto' : 'smooth', block: 'start' });
    });
  });

  // Mobile touch swipe left/right on preview device
  const storyVisualDevice = document.getElementById('story-device');
  if (storyVisualDevice) {
    let startX = 0;
    let startY = 0;
    let tracking = false;
    storyVisualDevice.addEventListener('touchstart', (e) => {
      if (desktopQuery.matches || e.touches.length !== 1) return;
      startX = e.touches[0].clientX;
      startY = e.touches[0].clientY;
      tracking = true;
    }, { passive: true });
    storyVisualDevice.addEventListener('touchend', (e) => {
      if (!tracking || desktopQuery.matches) return;
      tracking = false;
      const touch = e.changedTouches[0];
      const dx = touch.clientX - startX;
      const dy = touch.clientY - startY;
      if (Math.abs(dx) > 42 && Math.abs(dx) > Math.abs(dy) * 1.4) {
        const next = Math.max(0, Math.min(slides.length - 1, dx < 0 ? activeStep + 1 : activeStep - 1));
        if (next !== activeStep) {
          setStep(next);
          const label = dots[next]?.querySelector('.dot-label')?.textContent?.trim() || String(next);
          track('story_switch', { step: label, method: 'swipe' });
        }
      }
    }, { passive: true });
  }

  // ── Changelog Accordion ──
  document.querySelectorAll('.log-trigger').forEach((btn) => {
    btn.addEventListener('click', () => {
      const item = btn.closest('.log-item');
      if (!item) return;
      const open = item.classList.toggle('is-open');
      btn.setAttribute('aria-expanded', String(open));
      const version = btn.querySelector('.log-ver')?.textContent?.trim() || '';
      track('changelog_toggle', { version, open });
    });
  });

  // ── Scroll Reveal ──
  const reveals = document.querySelectorAll('.reveal');
  if ('IntersectionObserver' in window && !reduceMotion.matches) {
    const io = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add('is-in');
            io.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.14 },
    );
    reveals.forEach((el) => io.observe(el));
  } else {
    reveals.forEach((el) => el.classList.add('is-in'));
  }

  // ── Scroll Choreography (Hero Parallax + Storyboard Scrub + Watermark Drift) ──
  const nav = document.querySelector('.nav');
  const heroDevice = document.getElementById('hero-device');
  const storyDevice = document.getElementById('story-device');
  const footWord = document.getElementById('foot-word');
  const readBar = document.getElementById('read-bar');
  const supportsScrollTimeline = CSS.supports?.('animation-timeline', 'scroll()');

  let ticking = false;
  function onScroll() {
    if (ticking) return;
    ticking = true;
    requestAnimationFrame(() => {
      ticking = false;
      const y = window.scrollY;
      const vh = window.innerHeight;
      const docMax = Math.max(1, document.documentElement.scrollHeight - vh);

      nav?.classList.toggle('is-scrolled', y > 10);

      if (readBar && !supportsScrollTimeline && !reduceMotion.matches) {
        readBar.style.transform = `scaleX(${Math.min(1, Math.max(0, y / docMax))})`;
      }

      if (reduceMotion.matches) return;

      // Hero phone glides & straightens smoothly on scroll (desktop only for silky mobile scroll)
      if (heroDevice) {
        if (desktopQuery.matches) {
          const p = Math.min(1, Math.max(0, y / Math.max(1, vh * 0.9)));
          const rot = -2.5 + p * 2.5;
          const ty = p * -34;
          const sc = 1 - p * 0.035;
          heroDevice.style.transform = `translate3d(0, ${ty.toFixed(1)}px, 0) rotate(${rot.toFixed(2)}deg) scale(${sc.toFixed(3)})`;
        } else {
          heroDevice.style.transform = '';
        }
      }

      // Sticky storyboard advances smoothly with scroll (desktop only)
      if (storySection && desktopQuery.matches) {
        const rect = storySection.getBoundingClientRect();
        const scrollable = Math.max(1, storySection.offsetHeight - vh);
        const raw = -rect.top / scrollable;
        const progress = Math.min(1, Math.max(0, raw));
        const idx = Math.min(slides.length - 1, Math.floor(progress * slides.length));
        setStep(idx);

        if (storyDevice) {
          const wave = Math.sin(progress * Math.PI * 2);
          const ry = wave * 4;
          const rx = Math.cos(progress * Math.PI * 2) * 1.5;
          storyDevice.style.transform = `rotateY(${ry.toFixed(2)}deg) rotateX(${rx.toFixed(2)}deg)`;
        }
      } else if (storyDevice) {
        storyDevice.style.transform = '';
      }

      // Footer watermark subtle vertical drift (desktop only)
      if (footWord) {
        if (desktopQuery.matches) {
          const distFromBottom = Math.max(0, docMax - y);
          const t = Math.min(1, distFromBottom / vh);
          footWord.style.transform = `translate3d(0, ${(t * 28).toFixed(1)}px, 0)`;
        } else {
          footWord.style.transform = '';
        }
      }
    });
  }

  window.addEventListener('scroll', onScroll, { passive: true });
  window.addEventListener('resize', onScroll, { passive: true });
  onScroll();
})();
