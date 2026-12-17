// Beranda editorial: tombol "Muat lagi" (progressive enhancement).
// Tanpa JS, tautan menuju halaman berikutnya (?page=N). Dengan JS, halaman itu di-fetch dan
// kartu + tautan berikutnya disisipkan. Satu listener terdelegasi pada document (idempoten:
// pack ini dieksekusi ulang pada tiap transisi InstantClick, tetapi hanya mengikat sekali).

import { handleVideoClick } from './opiniVideos'; // Fork Opini Portal (OD-19)

const SELECTOR = '[data-opini-load-more]';

export async function loadMore(link, fetchFn = window.fetch.bind(window)) {
  if (link.dataset.loading === 'true') return;
  const container = link.closest('[data-opini-feed]');
  const list = container && container.querySelector('[data-opini-feed-list]');
  const holder = link.closest('[data-opini-feed-more]');
  if (!container || !list || !holder) return;

  const originalText = link.textContent;
  const status = container.querySelector('[data-opini-feed-status]');
  link.dataset.loading = 'true';
  link.setAttribute('aria-disabled', 'true');
  if (link.dataset.loadingText) link.textContent = link.dataset.loadingText;
  if (status) status.textContent = '';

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
    if (!nextList?.firstElementChild) throw new Error('feed list not found');

    const cards = Array.from(nextList.children, (node) =>
      document.importNode(node, true),
    );
    list.append(...cards);
    const nextHolder = doc.querySelector('[data-opini-feed-more]');
    if (nextHolder) {
      holder.replaceWith(document.importNode(nextHolder, true));
    } else {
      holder.remove();
    }
    cards[0].tabIndex = -1;
    cards[0].focus();
    if (status && nextList.dataset.loadedText)
      status.textContent = nextList.dataset.loadedText;
  } catch (_error) {
    // Gagal: kembalikan tautan agar pengguna dapat membuka halaman berikutnya secara biasa.
    link.textContent = originalText;
    link.removeAttribute('aria-disabled');
    delete link.dataset.loading;
    window.location.assign(link.href);
  }
}

// Sprint 1A: pengalih tab Terbaru/Terpopuler/Pilihan tanpa muat ulang halaman (progressive enhancement).
// Tanpa JS tautan tetap bekerja (href berisi #tulisan agar tidak loncat ke atas). Dengan JS: fetch HTML
// tab, ganti isi [data-opini-feed], perbarui aria-current, pushState; gulir dan fokus tetap di tab.
const TAB_SELECTOR = '[data-opini-feed-tabs] a';
let tabRequest = 0;
let tabPending = false;

export async function switchTab(
  link,
  {
    fetchFn = window.fetch.bind(window),
    push = true,
    // Jalur popstate (push: false) memakai replace agar riwayat Back tidak bertambah.
    navigate = (url) =>
      push ? window.location.assign(url) : window.location.replace(url),
  } = {},
) {
  const nav = link.closest('[data-opini-feed-tabs]');
  const feed = document.querySelector('[data-opini-feed]');
  const url = link.href;
  if (!nav || !feed) {
    navigate(url);
    return;
  }

  tabRequest += 1;
  tabPending = true;
  const request = tabRequest;
  const { scrollX, scrollY } = window;
  try {
    const response = await fetchFn(url, {
      headers: { Accept: 'text/html' },
      credentials: 'same-origin',
    });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    const doc = new DOMParser().parseFromString(
      await response.text(),
      'text/html',
    );
    const nextFeed = doc.querySelector('[data-opini-feed]');
    if (!nextFeed) throw new Error('feed not found');
    if (request !== tabRequest) return; // klik tab yang lebih baru sudah berjalan

    feed.replaceWith(document.importNode(nextFeed, true));
    const currentHref = link.getAttribute('href');
    nav.querySelectorAll('a').forEach((tab) => {
      if (tab.getAttribute('href') === currentHref) {
        tab.setAttribute('aria-current', 'page');
      } else {
        tab.removeAttribute('aria-current');
      }
    });
    if (push) {
      window.history.pushState({ opiniFeed: true }, '', url);
      window.dispatchEvent(new Event('opini:feed-change'));
    }
    const status = document.querySelector('[data-opini-tabs-status]');
    const list = document.querySelector('[data-opini-feed-list]');
    if (status) {
      // Kosongkan dulu agar pengumuman yang sama (jumlah sama) tetap dibacakan ulang.
      status.textContent = '';
      const message =
        list?.dataset.loadedText || nextFeed.textContent.trim();
      setTimeout(() => {
        status.textContent = `${link.textContent.trim()}: ${message}`;
      }, 50);
    }
    link.focus({ preventScroll: true });
    window.scrollTo(scrollX, scrollY);
    tabPending = false;
  } catch (_error) {
    if (request === tabRequest) {
      tabPending = false;
      navigate(url);
    }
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
  const target = event.target.closest ? event.target : null;
  if (!target) return;
  if (handleVideoClick(event)) return; // Fork Opini Portal (OD-19): klik-untuk-memutar video
  const tab = target.closest(TAB_SELECTOR);
  if (tab) {
    event.preventDefault();
    if (tab.getAttribute('aria-current') !== 'page') {
      switchTab(tab);
    } else if (tabPending) {
      // Kembali ke tab aktif saat permintaan tab lain masih berjalan: batalkan permintaan itu.
      tabRequest += 1;
      tabPending = false;
    }
    return;
  }
  const link = target.closest(SELECTOR);
  if (!link) return;
  event.preventDefault();
  loadMore(link);
}

export function handlePopState(event) {
  if (!event.state?.opiniFeed) return;
  // Halaman ini bukan beranda bertab (mis. InstantClick sedang mengganti halaman): biarkan penanganan bawaan.
  if (!document.querySelector('[data-opini-feed-tabs]')) return;
  const href = window.location.pathname + window.location.search;
  const tab = Array.from(document.querySelectorAll(TAB_SELECTOR)).find(
    (a) => a.pathname + a.search === href,
  );
  if (tab) {
    switchTab(tab, { push: false });
  } else {
    window.location.reload();
  }
}

if (!window.__opiniHomeBound) {
  window.__opiniHomeBound = true;
  document.addEventListener('click', handleClick);
  window.addEventListener('popstate', handlePopState);
}

if (document.querySelector('[data-opini-feed-tabs]')) {
  // Tandai entri riwayat halaman ini (idempoten) agar popstate dari tab lain dikenali.
  window.history.replaceState({ ...window.history.state, opiniFeed: true }, '');
}
