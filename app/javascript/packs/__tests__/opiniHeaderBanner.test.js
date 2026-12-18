import {
  initHeaderBanner,
  initAllHeaderBanners,
  observePlaceholders,
} from '../opiniHeaderBanner';

// Fork Opini Portal (OD-20): slideshow banner di bawah navbar.
describe('opiniHeaderBanner', () => {
  const slide = (id, hidden, extraClass = '') => `
    <div class="opini-hb__slide" data-opini-hb-slide role="group" aria-roledescription="slide"
         aria-label="Slide ${id}" ${hidden ? 'hidden' : ''}>
      <div class="opini-hb__unit js-billboard ${extraClass}" data-display-unit data-id="${id}"><a href="/x">Iklan ${id}</a></div>
    </div>`;

  const markup = (count, { extraClass = {} } = {}) => `
    <section class="opini-hb opini-hb--multi" data-opini-header-banner-root data-interval="5000"
             role="region" aria-roledescription="carousel"
             data-slide-label="Slide {current} dari {total}" data-dot-label="Ke slide {number}">
      <div class="opini-hb__viewport" aria-live="off">
        ${Array.from({ length: count }, (_, i) => slide(i + 1, i > 0, extraClass[i + 1])).join('')}
      </div>
      <button type="button" data-opini-hb-prev hidden aria-label="Sebelumnya"></button>
      <button type="button" data-opini-hb-next hidden aria-label="Berikutnya"></button>
      <div data-opini-hb-controls hidden>
        <button type="button" data-opini-hb-toggle data-label-pause="Jeda" data-label-play="Putar" aria-label="Jeda"></button>
        ${Array.from({ length: count }, (_, i) => `<button type="button" data-opini-hb-dot aria-label="x" aria-current="${i === 0}"></button>`).join('')}
      </div>
    </section>`;

  const setup = (count, options) => {
    document.body.innerHTML = `<div data-opini-header-banner class="js-bb-c">${markup(count, options)}</div>`;
    const root = document.querySelector('[data-opini-header-banner-root]');
    initHeaderBanner(root);
    return root;
  };

  const visible = (root) =>
    [...root.querySelectorAll('[data-opini-hb-slide]')]
      .filter((s) => !s.hasAttribute('hidden'))
      .map((s) => s.querySelector('[data-display-unit]').dataset.id);

  const matchMediaMock = (matches) => {
    window.matchMedia = jest.fn().mockReturnValue({
      matches,
      addEventListener: jest.fn(),
      removeEventListener: jest.fn(),
    });
  };

  beforeEach(() => {
    jest.useFakeTimers();
    matchMediaMock(false);
    Object.defineProperty(document, 'visibilityState', { value: 'visible', configurable: true });
  });

  afterEach(() => {
    jest.useRealTimers();
    document.body.innerHTML = '';
  });

  it('shows only the first slide and reveals the controls', () => {
    const root = setup(3);
    expect(visible(root)).toEqual(['1']);
    expect(root.querySelector('[data-opini-hb-prev]').hasAttribute('hidden')).toBe(false);
    expect(root.querySelector('[data-opini-hb-controls]').hasAttribute('hidden')).toBe(false);
    expect(root.querySelector('[data-opini-hb-slide]').getAttribute('aria-label')).toBe('Slide 1 dari 3');
    expect(root.querySelectorAll('[data-opini-hb-dot]')[1].getAttribute('aria-label')).toBe('Ke slide 2');
  });

  it('advances automatically every 5 seconds and wraps around', () => {
    const root = setup(2);
    jest.advanceTimersByTime(5000);
    expect(visible(root)).toEqual(['2']);
    jest.advanceTimersByTime(5000);
    expect(visible(root)).toEqual(['1']);
  });

  it('is idempotent for the same root', () => {
    const root = setup(2);
    expect(initHeaderBanner(root)).toBeNull();
    jest.advanceTimersByTime(5000);
    expect(visible(root)).toEqual(['2']);
  });

  it('supports previous, next and dot navigation and updates aria-current', () => {
    const root = setup(3);
    root.querySelector('[data-opini-hb-next]').click();
    expect(visible(root)).toEqual(['2']);
    root.querySelector('[data-opini-hb-prev]').click();
    root.querySelector('[data-opini-hb-prev]').click();
    expect(visible(root)).toEqual(['3']);
    root.querySelectorAll('[data-opini-hb-dot]')[1].click();
    expect(visible(root)).toEqual(['2']);
    const current = [...root.querySelectorAll('[data-opini-hb-dot]')].map((d) => d.getAttribute('aria-current'));
    expect(current).toEqual(['false', 'true', 'false']);
  });

  it('pauses on hover and focus and resumes afterwards', () => {
    const root = setup(2);
    root.dispatchEvent(new MouseEvent('mouseenter'));
    jest.advanceTimersByTime(12000);
    expect(visible(root)).toEqual(['1']);
    root.dispatchEvent(new MouseEvent('mouseleave'));
    jest.advanceTimersByTime(5000);
    expect(visible(root)).toEqual(['2']);

    root.dispatchEvent(new FocusEvent('focusin'));
    jest.advanceTimersByTime(12000);
    expect(visible(root)).toEqual(['2']);
    root.dispatchEvent(new FocusEvent('focusout', { relatedTarget: null }));
    jest.advanceTimersByTime(5000);
    expect(visible(root)).toEqual(['1']);
  });

  it('pauses while the tab is hidden', () => {
    const root = setup(2);
    Object.defineProperty(document, 'visibilityState', { value: 'hidden', configurable: true });
    document.dispatchEvent(new Event('visibilitychange'));
    jest.advanceTimersByTime(12000);
    expect(visible(root)).toEqual(['1']);
    Object.defineProperty(document, 'visibilityState', { value: 'visible', configurable: true });
    document.dispatchEvent(new Event('visibilitychange'));
    jest.advanceTimersByTime(5000);
    expect(visible(root)).toEqual(['2']);
  });

  it('lets the user pause and resume with the toggle and updates its label', () => {
    const root = setup(2);
    const toggle = root.querySelector('[data-opini-hb-toggle]');
    toggle.click();
    expect(toggle.getAttribute('aria-label')).toBe('Putar');
    expect(root.querySelector('.opini-hb__viewport').getAttribute('aria-live')).toBe('polite');
    jest.advanceTimersByTime(12000);
    expect(visible(root)).toEqual(['1']);
    toggle.click();
    expect(toggle.getAttribute('aria-label')).toBe('Jeda');
    jest.advanceTimersByTime(5000);
    expect(visible(root)).toEqual(['2']);
  });

  it('does not autoplay with prefers-reduced-motion but still allows manual navigation', () => {
    matchMediaMock(true);
    const root = setup(2);
    jest.advanceTimersByTime(20000);
    expect(visible(root)).toEqual(['1']);
    root.querySelector('[data-opini-hb-next]').click();
    expect(visible(root)).toEqual(['2']);
  });

  it('navigates with ArrowLeft and ArrowRight', () => {
    const root = setup(3);
    root.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowRight', bubbles: true }));
    expect(visible(root)).toEqual(['2']);
    root.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowLeft', bubbles: true }));
    root.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowLeft', bubbles: true }));
    expect(visible(root)).toEqual(['3']);
  });

  it('swipes horizontally but ignores vertical scrolls', () => {
    const root = setup(3);
    const viewport = root.querySelector('.opini-hb__viewport');
    const touch = (type, x, y) => {
      const event = new Event(type, { bubbles: true });
      event.changedTouches = [{ clientX: x, clientY: y }];
      viewport.dispatchEvent(event);
    };
    touch('touchstart', 200, 10);
    touch('touchend', 100, 12);
    expect(visible(root)).toEqual(['2']);
    touch('touchstart', 100, 10);
    touch('touchend', 190, 12);
    expect(visible(root)).toEqual(['1']);
    touch('touchstart', 100, 10);
    touch('touchend', 60, 200);
    expect(visible(root)).toEqual(['1']);
  });

  it('renders a single slide without controls and without autoplay', () => {
    const root = setup(1);
    expect(root.querySelector('[data-opini-hb-prev]')).toBeNull();
    expect(root.querySelector('[data-opini-hb-controls]')).toBeNull();
    expect(root.getAttribute('role')).toBeNull();
    jest.advanceTimersByTime(20000);
    expect(visible(root)).toEqual(['1']);
  });

  it('drops slides hidden by the sponsor preference and renumbers the rest', () => {
    const root = setup(3, { extraClass: { 2: 'hidden' } });
    expect(root.querySelectorAll('[data-opini-hb-slide]')).toHaveLength(2);
    expect(root.querySelectorAll('[data-opini-hb-dot]')).toHaveLength(2);
    expect(root.querySelectorAll('[data-opini-hb-slide]')[1].getAttribute('aria-label')).toBe('Slide 2 dari 2');
  });

  it('keeps dots and slides aligned when several slides are dropped', () => {
    const root = setup(4, { extraClass: { 1: 'hidden', 4: 'hidden' } });
    expect(root.querySelectorAll('[data-opini-hb-slide]')).toHaveLength(2);
    expect(root.querySelectorAll('[data-opini-hb-dot]')).toHaveLength(2);
    root.querySelectorAll('[data-opini-hb-dot]')[1].click();
    expect(visible(root)).toEqual(['3']);
  });

  it('removes the banner when every slide is hidden', () => {
    document.body.innerHTML = `<div data-opini-header-banner>${markup(2, { extraClass: { 1: 'hidden', 2: 'hidden' } })}</div>`;
    initAllHeaderBanners();
    expect(document.querySelector('[data-opini-header-banner-root]')).toBeNull();
  });

  it('initializes content inserted asynchronously into the placeholder', async () => {
    document.body.innerHTML = '<div data-opini-header-banner class="js-bb-c"></div>';
    observePlaceholders();
    const placeholder = document.querySelector('[data-opini-header-banner]');
    placeholder.innerHTML = markup(2);
    // MutationObserver callbacks are microtasks.
    await Promise.resolve();
    await Promise.resolve();
    const root = placeholder.querySelector('[data-opini-header-banner-root]');
    expect(root.dataset.initialized).toBe('true');
    expect(root.querySelector('[data-opini-hb-prev]').hasAttribute('hidden')).toBe(false);
  });

  it('stops its timer once the banner leaves the document', () => {
    const root = setup(2);
    const spy = jest.spyOn(global, 'clearInterval');
    root.remove();
    jest.advanceTimersByTime(5000);
    expect(spy).toHaveBeenCalled();
  });
});
