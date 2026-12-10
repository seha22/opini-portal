// Halaman baca (F3): tombol "Salin tautan". Satu listener terdelegasi pada document;
// pack dieksekusi ulang pada transisi InstantClick tetapi hanya mengikat sekali.

const SELECTOR = '[data-opini-copy-link]';

function legacyCopy(text) {
  const area = document.createElement('textarea');
  area.value = text;
  area.setAttribute('readonly', '');
  area.style.position = 'fixed';
  area.style.opacity = '0';
  document.body.appendChild(area);
  area.select();
  try {
    return document.execCommand('copy');
  } finally {
    area.remove();
  }
}

export async function copyText(text, nav = window.navigator) {
  if (nav && nav.clipboard && typeof nav.clipboard.writeText === 'function') {
    try {
      await nav.clipboard.writeText(text);
      return true;
    } catch (_error) {
      // jatuh ke fallback
    }
  }
  try {
    return Boolean(legacyCopy(text));
  } catch (_error) {
    return false;
  }
}

export async function handleCopy(button) {
  const root = button.closest('.opini-share') || document;
  const status = root.querySelector('[data-opini-copy-status]');
  const ok = await copyText(button.dataset.url || window.location.href);
  if (status) {
    // Kosongkan dulu supaya pengumuman yang sama tetap dibacakan ulang.
    status.textContent = '';
    status.textContent = ok
      ? button.dataset.copiedText || ''
      : button.dataset.failedText || '';
  }
  return ok;
}

export function handleClick(event) {
  const button = event.target.closest && event.target.closest(SELECTOR);
  if (!button) return;
  event.preventDefault();
  handleCopy(button);
}

// UX5 (UX-07): halaman di-cache untuk semua penonton, jadi ajakan "Lengkapi bio Anda" dirender tersembunyi dan
// diaktifkan di sini bila id pengguna login (body[data-user], diisi inisialisasi Forem) sama dengan pemiliknya.
const OWNER_SELECTOR = '[data-opini-owner-id]';

export function revealOwnerPrompts(root = document) {
  const prompts = root.querySelectorAll(OWNER_SELECTOR);
  if (!prompts.length) return;
  let userId;
  try {
    userId = JSON.parse(document.body.dataset.user || 'null')?.id;
  } catch (_error) {
    return;
  }
  if (userId === undefined || userId === null) return;
  prompts.forEach((node) => {
    if (String(node.dataset.opiniOwnerId) === String(userId)) {
      node.hidden = false; // eslint-disable-line no-param-reassign
    }
  });
}

function revealWhenReady() {
  if (document.body?.dataset?.userStatus !== 'logged-in') return;
  if (document.body.getAttribute('data-loaded') === 'true') {
    revealOwnerPrompts();
    return;
  }
  // Data pengguna belum siap: tunggu inisialisasi dasar Forem (sekali, dengan batas waktu 10 detik).
  let tries = 0;
  const timer = setInterval(() => {
    tries += 1;
    if (document.body.getAttribute('data-loaded') === 'true') {
      clearInterval(timer);
      revealOwnerPrompts();
    } else if (tries > 100) {
      clearInterval(timer);
    }
  }, 100);
}

if (typeof document !== 'undefined' && document.body) revealWhenReady();

if (!window.__opiniArticleBound) {
  window.__opiniArticleBound = true;
  document.addEventListener('click', handleClick);
}
