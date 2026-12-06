// Menandai tautan kanal aktif (aria-current) pada #opini-channel-bar.
// Bar berada di luar #page-content sehingga pack ini hanya dimuat sekali per full page load;
// pemanggilan ulang tetap aman (idempoten) lewat guard window.__opiniChannelBarBound.
const markCurrentChannel = () => {
  const path = window.location.pathname.replace(/\/+$/, '') || '/';
  document
    .querySelectorAll('#opini-channel-bar .opini-channel-bar__link')
    .forEach((link) => {
      const href = (link.getAttribute('href') || '').replace(/\/+$/, '') || '/';
      if (href === path) {
        link.setAttribute('aria-current', 'page');
      } else {
        link.removeAttribute('aria-current');
      }
    });
};

markCurrentChannel();

if (!window.__opiniChannelBarBound) {
  window.__opiniChannelBarBound = true;
  if (window.InstantClick) {
    window.InstantClick.on('change', markCurrentChannel);
  }
  window.addEventListener('popstate', markCurrentChannel);
}
