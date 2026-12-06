// Beranda editorial: tombol "Muat lagi" (progressive enhancement).
// Tanpa JS, tautan menuju halaman berikutnya (?page=N). Dengan JS, halaman itu di-fetch dan
// kartu + tautan berikutnya disisipkan. Satu listener terdelegasi pada document (idempoten:
// pack ini dieksekusi ulang pada tiap transisi InstantClick, tetapi hanya mengikat sekali).

const SELECTOR = '[data-opini-load-more]';

export async function loadMore(link, fetchFn = window.fetch.bind(window)) {
  if (link.dataset.loading === 'true') return;
  const container = link.closest('[data-opini-feed]');
  const list = container && container.querySelector('[data-opini-feed-list]');
  const holder = link.closest('[data-opini-feed-more]');
  if (!container || !list || !holder) return;

  const originalText = link.textContent;
  link.dataset.loading = 'true';
  link.setAttribute('aria-disabled', 'true');
  if (link.dataset.loadingText) link.textContent = link.dataset.loadingText;

  try {
    const response = await fetchFn(link.href, {
      headers: { Accept: 'text/html' },
      credentials: 'same-origin',
    });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    const doc = new DOMParser().parseFromString(
      await response.text(),
      'text/html',
    );
    const nextList = doc.querySelector('[data-opini-feed-list]');
    if (!nextList) throw new Error('feed list not found');

    Array.from(nextList.children).forEach((node) =>
      list.appendChild(document.importNode(node, true)),
    );
    const nextHolder = doc.querySelector('[data-opini-feed-more]');
    if (nextHolder) {
      holder.replaceWith(document.importNode(nextHolder, true));
    } else {
      holder.remove();
    }
  } catch (_error) {
    // Gagal: kembalikan tautan agar pengguna dapat membuka halaman berikutnya secara biasa.
    link.textContent = originalText;
    link.removeAttribute('aria-disabled');
    delete link.dataset.loading;
    window.location.assign(link.href);
  }
}

export function handleClick(event) {
  if (
    event.defaultPrevented ||
    event.button !== 0 ||
    event.metaKey ||
    event.ctrlKey ||
    event.shiftKey ||
    event.altKey
  ) {
    return;
  }
  const link = event.target.closest && event.target.closest(SELECTOR);
  if (!link) return;
  event.preventDefault();
  loadMore(link);
}

if (!window.__opiniHomeBound) {
  window.__opiniHomeBound = true;
  document.addEventListener('click', handleClick);
}
