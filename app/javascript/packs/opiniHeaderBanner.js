// Fork Opini Portal (OD-20): slideshow banner di bawah navbar (progressive enhancement).
// HTML slide diisi async oleh billboard.js ke placeholder [data-opini-header-banner] (kelas js-bb-c), termasuk
// pelacakan impresi/klik bawaan Forem. Modul ini hanya menambah perilaku slideshow pada hasil sisipan itu.
// Tanpa modul ini slide pertama tetap tampil (slide lain memakai atribut hidden dan kontrol tersembunyi).
// Slide tersembunyi tidak berpotongan dengan viewport, sehingga impresinya baru tercatat saat slide tampil.

const ROOT_SELECTOR = '[data-opini-header-banner-root]';
const PLACEHOLDER_SELECTOR = '[data-opini-header-banner]';
const DEFAULT_INTERVAL = 5000;
const MIN_INTERVAL = 2000;
const SWIPE_THRESHOLD = 40;

const instances = new WeakMap();

function format(template, values) {
  return Object.entries(values).reduce(
    (text, [key, value]) => text.split(`{${key}}`).join(String(value)),
    template || '',
  );
}

function prefersReducedMotion() {
  return (
    typeof window.matchMedia === 'function' &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches
  );
}

function setHidden(element, hidden) {
  if (!element) return;
  if (hidden) element.setAttribute('hidden', '');
  else element.removeAttribute('hidden');
}

// Slide yang unit billboardnya disembunyikan (pengaturan "tampilkan sponsor" milik anggota) dibuang
// supaya tidak ada slide kosong dalam putaran.
function pruneHiddenSlides(root) {
  // Snapshot dot supaya indeks tidak bergeser setelah penghapusan.
  const dots = [...root.querySelectorAll('[data-opini-hb-dot]')];
  root.querySelectorAll('[data-opini-hb-slide]').forEach((slide, index) => {
    const unit = slide.querySelector('[data-display-unit]');
    if (!unit || !unit.classList.contains('hidden')) return;
    slide.remove();
    dots[index]?.remove();
  });
}

function relabel(root, slides, dots) {
  const slideTemplate = root.dataset.slideLabel;
  const dotTemplate = root.dataset.dotLabel;
  slides.forEach((slide, index) => {
    if (slideTemplate) {
      slide.setAttribute(
        'aria-label',
        format(slideTemplate, { current: index + 1, total: slides.length }),
      );
    }
    if (dots[index] && dotTemplate) {
      dots[index].setAttribute('aria-label', format(dotTemplate, { number: index + 1 }));
    }
  });
}

function simplify(root, slides) {
  // Satu slide: banner bersih tanpa kontrol dan tanpa semantik carousel.
  root.classList.remove('opini-hb--multi');
  root.removeAttribute('role');
  root.removeAttribute('aria-roledescription');
  root
    .querySelectorAll('[data-opini-hb-prev], [data-opini-hb-next], [data-opini-hb-controls]')
    .forEach((element) => element.remove());
  slides.forEach((slide) => {
    slide.removeAttribute('role');
    slide.removeAttribute('aria-roledescription');
    slide.removeAttribute('aria-label');
    setHidden(slide, false);
  });
}

export function initHeaderBanner(root) {
  if (!root || root.dataset.initialized === 'true') return null;
  root.dataset.initialized = 'true';

  pruneHiddenSlides(root);
  let slides = [...root.querySelectorAll('[data-opini-hb-slide]')];
  if (slides.length === 0) {
    root.remove();
    return null;
  }
  if (slides.length === 1) {
    simplify(root, slides);
    return null;
  }

  const viewport = root.querySelector('.opini-hb__viewport');
  const prevButton = root.querySelector('[data-opini-hb-prev]');
  const nextButton = root.querySelector('[data-opini-hb-next]');
  const controls = root.querySelector('[data-opini-hb-controls]');
  const toggle = root.querySelector('[data-opini-hb-toggle]');
  const dots = [...root.querySelectorAll('[data-opini-hb-dot]')];
  const interval = Math.max(
    MIN_INTERVAL,
    parseInt(root.dataset.interval, 10) || DEFAULT_INTERVAL,
  );

  relabel(root, slides, dots);
  [prevButton, nextButton, controls].forEach((element) => setHidden(element, false));

  let current = 0;
  let timer = null;
  let hovering = false;
  let focusing = false;
  let userPaused = false;
  let touchStart = null;

  const motionReduced = () => prefersReducedMotion();
  const shouldRun = () =>
    !userPaused &&
    !hovering &&
    !focusing &&
    !motionReduced() &&
    document.visibilityState !== 'hidden';

  function show(index, { animate = true } = {}) {
    current = (index + slides.length) % slides.length;
    slides.forEach((slide, slideIndex) => {
      const active = slideIndex === current;
      setHidden(slide, !active);
      slide.classList.toggle('is-active', active);
      if (active && animate && !motionReduced()) {
        slide.classList.remove('is-entering');
        // eslint-disable-next-line no-void
        void slide.offsetWidth; // mulai ulang animasi masuk
        slide.classList.add('is-entering');
      }
    });
    dots.forEach((dot, dotIndex) => {
      dot.setAttribute('aria-current', String(dotIndex === current));
    });
  }

  function stop() {
    if (timer) clearInterval(timer);
    timer = null;
  }

  let motionQuery = null;

  function destroy() {
    stop();
    document.removeEventListener('visibilitychange', sync);
    if (motionQuery && typeof motionQuery.removeEventListener === 'function') {
      motionQuery.removeEventListener('change', sync);
    }
    instances.delete(root);
  }

  function tick() {
    if (!root.isConnected) {
      destroy();
      return;
    }
    show(current + 1);
  }

  function sync() {
    if (!root.isConnected) {
      destroy();
      return;
    }
    // Saat putaran berhenti, pembaca layar perlu diberi tahu perubahan slide.
    viewport?.setAttribute('aria-live', shouldRun() ? 'off' : 'polite');
    if (toggle) setHidden(toggle, motionReduced());
    if (shouldRun()) {
      if (!timer) timer = setInterval(tick, interval);
    } else {
      stop();
    }
  }

  function go(index) {
    show(index);
    if (timer) {
      // Mulai ulang hitungan supaya slide yang baru dipilih tidak langsung berganti.
      stop();
      sync();
    }
  }

  prevButton?.addEventListener('click', () => go(current - 1));
  nextButton?.addEventListener('click', () => go(current + 1));
  dots.forEach((dot, index) => dot.addEventListener('click', () => go(index)));

  toggle?.addEventListener('click', () => {
    userPaused = !userPaused;
    const label = userPaused ? toggle.dataset.labelPlay : toggle.dataset.labelPause;
    if (label) toggle.setAttribute('aria-label', label);
    toggle.classList.toggle('is-paused', userPaused);
    sync();
  });

  root.addEventListener('mouseenter', () => {
    hovering = true;
    sync();
  });
  root.addEventListener('mouseleave', () => {
    hovering = false;
    sync();
  });
  root.addEventListener('focusin', () => {
    focusing = true;
    sync();
  });
  root.addEventListener('focusout', (event) => {
    if (!root.contains(event.relatedTarget)) {
      focusing = false;
      sync();
    }
  });

  root.addEventListener('keydown', (event) => {
    if (event.key === 'ArrowLeft') {
      event.preventDefault();
      go(current - 1);
    } else if (event.key === 'ArrowRight') {
      event.preventDefault();
      go(current + 1);
    }
  });

  (viewport || root).addEventListener(
    'touchstart',
    (event) => {
      const touch = event.changedTouches && event.changedTouches[0];
      touchStart = touch ? { x: touch.clientX, y: touch.clientY } : null;
    },
    { passive: true },
  );
  (viewport || root).addEventListener(
    'touchend',
    (event) => {
      const touch = event.changedTouches && event.changedTouches[0];
      if (!touchStart || !touch) return;
      const dx = touch.clientX - touchStart.x;
      const dy = touch.clientY - touchStart.y;
      touchStart = null;
      if (Math.abs(dx) >= SWIPE_THRESHOLD && Math.abs(dx) > Math.abs(dy)) {
        go(dx < 0 ? current + 1 : current - 1);
      }
    },
    { passive: true },
  );

  document.addEventListener('visibilitychange', sync);
  if (typeof window.matchMedia === 'function') {
    motionQuery = window.matchMedia('(prefers-reduced-motion: reduce)');
    if (motionQuery && typeof motionQuery.addEventListener === 'function') {
      motionQuery.addEventListener('change', sync);
    }
  }

  show(0, { animate: false });
  sync();

  const instance = { show, go, destroy, sync, root };
  instances.set(root, instance);
  return instance;
}

export function initAllHeaderBanners(scope = document) {
  scope.querySelectorAll(ROOT_SELECTOR).forEach((root) => initHeaderBanner(root));
}

// Konten slide disisipkan async oleh billboard.js: pantau placeholder dan inisialisasi saat isinya datang.
export function observePlaceholders(scope = document) {
  scope.querySelectorAll(PLACEHOLDER_SELECTOR).forEach((placeholder) => {
    if (placeholder.dataset.opiniHbObserved === 'true') return;
    placeholder.dataset.opiniHbObserved = 'true';
    initAllHeaderBanners(placeholder);
    if (typeof MutationObserver === 'function') {
      new MutationObserver(() => initAllHeaderBanners(placeholder)).observe(placeholder, {
        childList: true,
        subtree: true,
      });
    }
  });
}

export function initHeaderBannerPack() {
  observePlaceholders();
  if (window.InstantClick && !window._opiniHeaderBannerRegistered) {
    window._opiniHeaderBannerRegistered = true;
    window.InstantClick.on('change', () => observePlaceholders());
  }
}

initHeaderBannerPack();
