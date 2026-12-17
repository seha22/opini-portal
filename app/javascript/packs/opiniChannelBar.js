// Baris kanal berada di luar #page-content, sehingga bertahan saat InstantClick.
const channelBar = document.getElementById('opini-channel-bar');

if (channelBar && !window.__opiniChannelBarBound) {
  window.__opiniChannelBarBound = true;
  const more = channelBar.querySelector('[data-opini-channel-more]');
  const toggle = more?.querySelector('[data-opini-channel-toggle]');
  const panel = toggle && document.getElementById(toggle.getAttribute('aria-controls'));
  const primaryLinks = document.querySelectorAll('#opini-primary-nav a');

  const setExpanded = (expanded) => {
    toggle.setAttribute('aria-expanded', String(expanded));
    panel.hidden = !expanded;
  };

  const syncNavigation = () => {
    const path = window.location.pathname.replace(/\/+$/, '') || '/';
    const hash = window.location.hash === '#tulisan' ? '#tulisan' : '';
    primaryLinks.forEach((link) => {
      const exact = link.pathname === path && (path !== '/' || link.hash === hash);
      const nested = link.hasAttribute('data-nav-branch') && path.startsWith(`${link.pathname}/`);
      if (exact || nested) link.setAttribute('aria-current', link.hash || nested ? 'location' : 'page');
      else link.removeAttribute('aria-current');
    });
    let activeLink;
    channelBar.querySelectorAll('.opini-channel-bar__link[href]').forEach((link) => {
      const href = link.pathname.replace(/\/+$/, '') || '/';
      if (href === path || (href.startsWith('/t/') && path.startsWith(`${href}/`))) {
        link.setAttribute('aria-current', 'page');
        activeLink = link;
      } else {
        link.removeAttribute('aria-current');
      }
    });

    if (panel) {
      const activeInPanel = panel.contains(activeLink);
      toggle.classList.toggle('opini-channel-bar__link--active', activeInPanel);
      if (activeInPanel) {
        toggle.setAttribute('aria-describedby', activeLink.id);
      } else {
        toggle.removeAttribute('aria-describedby');
      }
      setExpanded(false);
    }
  };

  if (panel) {
    toggle.addEventListener('click', () => setExpanded(panel.hidden));

    more.addEventListener('keydown', (event) => {
      if (event.key === 'Escape' && !panel.hidden) {
        event.preventDefault();
        setExpanded(false);
        toggle.focus();
      }
    });

    more.addEventListener('focusout', (event) => {
      if (!more.contains(event.relatedTarget)) {
        setExpanded(false);
      }
    });

    document.addEventListener('click', (event) => {
      if (!more.contains(event.target)) {
        setExpanded(false);
      }
    });
  }

  syncNavigation();
  window.InstantClick?.on('change', syncNavigation);
  window.addEventListener('popstate', syncNavigation);
  window.addEventListener('hashchange', syncNavigation);
  window.addEventListener('opini:feed-change', syncNavigation);
}
