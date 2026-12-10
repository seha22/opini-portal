import { loadMore, handleClick, switchTab } from '../opiniHome';

const pageOne = `
  <section data-opini-feed>
    <div data-opini-feed-list><article id="a1">Satu</article></div>
    <p data-opini-feed-status aria-live="polite"></p>
    <p data-opini-feed-more>
      <a id="more" href="/?page=2" data-opini-load-more data-loading-text="Memuat…">Muat lagi</a>
    </p>
  </section>`;

const pageTwo = (withNext) => `
  <html><body><section data-opini-feed>
    <div data-opini-feed-list data-loaded-text="2 tulisan dimuat.">
      <article id="a2">Dua</article><article id="a3">Tiga</article>
    </div>
    ${
      withNext
        ? '<p data-opini-feed-more><a id="more" href="/?page=3" data-opini-load-more>Muat lagi</a></p>'
        : ''
    }
  </section></body></html>`;

const okResponse = (html) =>
  Promise.resolve({ ok: true, text: () => Promise.resolve(html) });

describe('opiniHome load more', () => {
  beforeEach(() => {
    document.body.innerHTML = pageOne;
  });

  it('appends the next page, moves focus to its first card and announces the result', async () => {
    const fetchFn = jest.fn(() => okResponse(pageTwo(true)));
    const link = document.getElementById('more');
    link.focus();
    await loadMore(link, fetchFn);

    expect(fetchFn).toHaveBeenCalledTimes(1);
    const ids = Array.from(
      document.querySelectorAll('[data-opini-feed-list] article'),
    ).map((n) => n.id);
    expect(ids).toEqual(['a1', 'a2', 'a3']);
    expect(document.activeElement.id).toBe('a2');
    expect(document.activeElement.getAttribute('tabindex')).toBe('-1');
    expect(document.querySelector('[aria-live="polite"]').textContent).toBe(
      '2 tulisan dimuat.',
    );
    expect(document.getElementById('more').getAttribute('href')).toBe(
      '/?page=3',
    );
  });

  it('removes the load-more control on the last page', async () => {
    await loadMore(document.getElementById('more'), () =>
      okResponse(pageTwo(false)),
    );
    expect(document.querySelector('[data-opini-feed-more]')).toBeNull();
    expect(
      document.querySelectorAll('[data-opini-feed-list] article'),
    ).toHaveLength(3);
    expect(document.activeElement.id).toBe('a2');
  });

  it('ignores a second click while a request is in flight', async () => {
    const fetchFn = jest.fn(() => okResponse(pageTwo(true)));
    const link = document.getElementById('more');
    await Promise.all([loadMore(link, fetchFn), loadMore(link, fetchFn)]);
    expect(fetchFn).toHaveBeenCalledTimes(1);
  });

  it('intercepts plain clicks only', () => {
    const link = document.getElementById('more');
    const plain = new MouseEvent('click', {
      bubbles: true,
      cancelable: true,
      button: 0,
    });
    const modified = new MouseEvent('click', {
      bubbles: true,
      cancelable: true,
      button: 0,
      ctrlKey: true,
    });
    window.fetch = jest.fn(() => okResponse(pageTwo(false)));

    link.dispatchEvent(modified);
    handleClick(modified);
    expect(modified.defaultPrevented).toBe(false);

    handleClick({
      ...plain,
      target: link,
      preventDefault: jest.fn(),
      defaultPrevented: false,
      button: 0,
    });
    expect(window.fetch).toHaveBeenCalledTimes(1);
  });
});

describe('opiniHome feed tabs', () => {
  const tabsPage = (current) => `
    <nav id="tulisan" data-opini-feed-tabs>
      <a id="t-terbaru" href="/#tulisan"${current === 'terbaru' ? ' aria-current="page"' : ''}>Terbaru</a>
      <a id="t-terpopuler" href="/?filter=terpopuler#tulisan"${current === 'terpopuler' ? ' aria-current="page"' : ''}>Terpopuler</a>
    </nav>
    <p data-opini-tabs-status aria-live="polite"></p>
    <section data-opini-feed>
      <div data-opini-feed-list data-loaded-text="1 tulisan dimuat."><article id="${current}">${current}</article></div>
    </section>`;
  const popularResponse = () =>
    okResponse(`<html><body>${tabsPage('terpopuler')}</body></html>`);

  beforeEach(() => {
    document.body.innerHTML = tabsPage('terbaru');
    window.history.replaceState(null, '', '/');
    window.scrollTo = jest.fn();
  });

  it('swaps the feed, updates aria-current, keeps focus on the tab and pushes history', async () => {
    const fetchFn = jest.fn(popularResponse);
    const link = document.getElementById('t-terpopuler');
    link.focus();
    await switchTab(link, { fetchFn });

    expect(fetchFn).toHaveBeenCalledTimes(1);
    expect(document.querySelector('[data-opini-feed-list] article').id).toBe(
      'terpopuler',
    );
    expect(
      document.getElementById('t-terpopuler').getAttribute('aria-current'),
    ).toBe('page');
    expect(
      document.getElementById('t-terbaru').hasAttribute('aria-current'),
    ).toBe(false);
    expect(document.activeElement.id).toBe('t-terpopuler');
    await new Promise((resolve) => setTimeout(resolve, 80));
    expect(document.querySelector('[data-opini-tabs-status]').textContent).toBe(
      'Terpopuler: 1 tulisan dimuat.',
    );
    expect(window.location.search).toBe('?filter=terpopuler');
    expect(window.history.state).toEqual({ opiniFeed: true });
  });

  it('does not push history when restoring (popstate)', async () => {
    const before = window.history.length;
    await switchTab(document.getElementById('t-terpopuler'), {
      fetchFn: popularResponse,
      push: false,
    });
    expect(window.history.length).toBe(before);
  });

  it('falls back to normal navigation when the fetch fails', async () => {
    const navigate = jest.fn();
    await switchTab(document.getElementById('t-terpopuler'), {
      fetchFn: () => Promise.reject(new Error('offline')),
      navigate,
    });
    expect(navigate).toHaveBeenCalledWith(
      expect.stringContaining('/?filter=terpopuler'),
    );
    expect(document.querySelector('[data-opini-feed-list] article').id).toBe(
      'terbaru',
    );
  });

  it('falls back when the response has no feed', async () => {
    const navigate = jest.fn();
    await switchTab(document.getElementById('t-terpopuler'), {
      fetchFn: () => okResponse('<html><body><p>galat</p></body></html>'),
      navigate,
    });
    expect(navigate).toHaveBeenCalledTimes(1);
  });

  it('intercepts a plain tab click but not a modified one', () => {
    window.fetch = jest.fn(popularResponse);
    const link = document.getElementById('t-terpopuler');
    const plain = new MouseEvent('click', { bubbles: true, cancelable: true });
    link.dispatchEvent(plain);
    expect(plain.defaultPrevented).toBe(true);

    const modified = new MouseEvent('click', {
      bubbles: true,
      cancelable: true,
      ctrlKey: true,
    });
    link.dispatchEvent(modified);
    expect(modified.defaultPrevented).toBe(false);
  });

  it('cancels a pending tab request when the active tab is clicked again', async () => {
    let resolveFetch;
    window.fetch = jest.fn(
      () =>
        new Promise((resolve) => {
          resolveFetch = () =>
            resolve({
              ok: true,
              text: () =>
                Promise.resolve(
                  `<html><body>${tabsPage('terpopuler')}</body></html>`,
                ),
            });
        }),
    );
    document
      .getElementById('t-terpopuler')
      .dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }));
    document
      .getElementById('t-terbaru')
      .dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }));
    resolveFetch();
    await new Promise((resolve) => setTimeout(resolve, 10));
    expect(document.querySelector('[data-opini-feed-list] article').id).toBe(
      'terbaru',
    );
    expect(
      document.getElementById('t-terbaru').getAttribute('aria-current'),
    ).toBe('page');
  });

  it('swallows a click on the current tab without fetching', () => {
    window.fetch = jest.fn();
    const link = document.getElementById('t-terbaru');
    const event = new MouseEvent('click', { bubbles: true, cancelable: true });
    link.dispatchEvent(event);
    expect(event.defaultPrevented).toBe(true);
    expect(window.fetch).not.toHaveBeenCalled();
  });
});
