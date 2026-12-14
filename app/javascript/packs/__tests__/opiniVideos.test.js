import { playVideo } from '../opiniVideos';
import '../opiniHome';

// Fork Opini Portal (OD-19 Fase 2): klik-untuk-memutar kartu video YouTube.
describe('opiniHome video click-to-play', () => {
  const A = 'dQw4w9WgXcQ';
  const B = 'abcdefghijk';

  const card = (id, vertical, title) => `
    <a class="opini-videos__card" id="v-${id}" href="https://www.youtube.com/watch?v=${id}"
       target="_blank" rel="noopener noreferrer" data-opini-video="${id}"
       data-opini-video-vertical="${vertical}">
      <span class="opini-videos__thumb"><img src="https://img.youtube.com/vi/${id}/hqdefault.jpg" alt="${title}"></span>
      <span class="opini-videos__title">${title}</span>
    </a>`;

  const click = (el, init = {}) => {
    const event = new MouseEvent('click', {
      bubbles: true,
      cancelable: true,
      button: 0,
      ...init,
    });
    el.dispatchEvent(event);
    return event;
  };

  beforeEach(() => {
    document.body.innerHTML = `<section class="opini-videos">${card(A, false, 'Satu')}${card(B, true, 'Dua')}</section>`;
  });

  it('does not load any iframe before a click', () => {
    expect(document.querySelector('iframe')).toBeNull();
  });

  it('replaces the thumbnail with a nocookie autoplay iframe built from the validated id', () => {
    const event = click(document.getElementById(`v-${A}`).querySelector('img'));
    expect(event.defaultPrevented).toBe(true);
    const frame = document.querySelector('iframe');
    expect(frame.getAttribute('src')).toBe(
      `https://www.youtube-nocookie.com/embed/${A}?autoplay=1&rel=0&playsinline=1`,
    );
    expect(frame.title).toBe('Satu');
    expect(frame.getAttribute('allow')).toBe(
      'autoplay; encrypted-media; picture-in-picture',
    );
    expect(frame.hasAttribute('allowfullscreen')).toBe(true);
    expect(frame.getAttribute('referrerpolicy')).toBe(
      'strict-origin-when-cross-origin',
    );
    expect(
      document.querySelector('.opini-videos__card--playing'),
    ).not.toBeNull();
    expect(document.querySelector(`#v-${A} img`)).toBeNull();
  });

  it('lets modified clicks and non-primary buttons open the link normally', () => {
    const link = document.getElementById(`v-${A}`);
    [
      { ctrlKey: true },
      { metaKey: true },
      { shiftKey: true },
      { button: 1 },
    ].forEach((init) => {
      expect(click(link, init).defaultPrevented).toBe(false);
    });
    expect(document.querySelector('iframe')).toBeNull();
  });

  it('plays one video at a time and restores the previous thumbnail', () => {
    click(document.getElementById(`v-${A}`));
    click(document.getElementById(`v-${B}`));
    expect(document.querySelectorAll('iframe')).toHaveLength(1);
    expect(document.querySelector('iframe').getAttribute('src')).toContain(B);
    const first = document.getElementById(`v-${A}`);
    expect(first.querySelector('img').getAttribute('src')).toBe(
      `https://img.youtube.com/vi/${A}/hqdefault.jpg`,
    );
    expect(first.querySelector('iframe')).toBeNull();
    expect(first.classList.contains('opini-videos__card--playing')).toBe(false);
  });

  it('closes the player with the close button or Escape and restores the link', () => {
    click(document.getElementById(`v-${A}`));
    document.querySelector('.opini-videos__close').click();
    expect(document.querySelector('iframe')).toBeNull();
    expect(document.activeElement.id).toBe(`v-${A}`);

    click(document.getElementById(`v-${A}`));
    document
      .querySelector('.opini-videos__card--playing')
      .dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
    expect(document.querySelector('iframe')).toBeNull();
    expect(document.getElementById(`v-${A}`)).not.toBeNull();
  });

  it('ignores a card whose id is not a valid YouTube id', () => {
    document.body.innerHTML =
      '<a href="https://evil.com" data-opini-video="x&quot;&gt;&lt;b" id="bad">bad</a>';
    const link = document.getElementById('bad');
    expect(playVideo(link)).toBe(false);
    expect(click(link).defaultPrevented).toBe(false);
    expect(document.querySelector('iframe')).toBeNull();
  });
});
