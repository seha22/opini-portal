import { loadMore, handleClick } from '../opiniHome';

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
