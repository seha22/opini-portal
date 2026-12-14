// Fork Opini Portal (OD-19 Fase 2): kartu "Tonton Video Populer" (progressive enhancement).
// Tanpa JS, kartu adalah tautan ke YouTube (tab baru). Dengan JS, klik biasa mengganti kartu dengan iframe
// youtube-nocookie di tempat yang sama. Tidak ada iframe/skrip pihak ketiga sebelum klik. URL embed SELALU
// dibangun dari ID yang divalidasi di sini (bukan dari atribut href), satu video aktif sekali waktu.

const VIDEO_SELECTOR = '[data-opini-video]';
const VIDEO_ID = /^[A-Za-z0-9_-]{11}$/;
const originals = new WeakMap(); // kartu pemutar (div) -> tautan asli

function restore(player) {
  const original = originals.get(player);
  if (original) player.replaceWith(original);
  originals.delete(player);
}

export function playVideo(link) {
  const id = link.dataset.opiniVideo;
  if (!VIDEO_ID.test(id || '')) return false;

  document.querySelectorAll('.opini-videos__card--playing').forEach(restore);

  const title = link.querySelector('.opini-videos__title')?.textContent.trim();
  const frame = document.createElement('iframe');
  frame.src = `https://www.youtube-nocookie.com/embed/${id}?autoplay=1&rel=0&playsinline=1`;
  frame.title = title || 'Video';
  frame.setAttribute('allow', 'autoplay; encrypted-media; picture-in-picture');
  frame.setAttribute('allowfullscreen', '');
  frame.setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
  frame.className = 'opini-videos__frame';

  const player = document.createElement('div');
  player.className = `${link.className} opini-videos__card--playing`;
  const stage = document.createElement('span');
  stage.className = 'opini-videos__thumb';
  stage.append(frame);
  player.append(stage);
  if (title) {
    const caption = document.createElement('span');
    caption.className = 'opini-videos__title';
    caption.textContent = title;
    player.append(caption);
  }
  const close = document.createElement('button');
  close.type = 'button';
  close.className = 'opini-videos__close';
  close.textContent = '×';
  close.setAttribute('aria-label', `Tutup: ${title || 'video'}`);
  close.addEventListener('click', () => {
    restore(player);
    link.focus();
  });
  player.append(close);
  player.addEventListener('keydown', (event) => {
    if (event.key === 'Escape') close.click();
  });
  originals.set(player, link);
  link.replaceWith(player);
  close.focus();
  return true;
}

export function handleVideoClick(event) {
  const target = event.target.closest ? event.target : null;
  const link = target && target.closest(VIDEO_SELECTOR);
  if (!link) return false;
  if (event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) {
    return false;
  }
  if (!playVideo(link)) return false;
  event.preventDefault();
  return true;
}
