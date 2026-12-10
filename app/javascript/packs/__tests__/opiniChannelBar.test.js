describe('opiniChannelBar', () => {
  let button;
  let panel;
  let onChange;

  beforeEach(() => {
    document.body.innerHTML = `
      <nav id="opini-channel-bar">
        <a class="opini-channel-bar__link" href="/">Beranda</a>
        <div data-opini-channel-more>
          <button data-opini-channel-toggle aria-expanded="false" aria-controls="more">Lainnya</button>
          <ul id="more" hidden>
            <li><a class="opini-channel-bar__link" href="/t/hiburan" id="other-channel">Hiburan</a></li>
          </ul>
        </div>
      </nav>`;
    button = document.querySelector('button');
    panel = document.querySelector('#more');
    window.InstantClick = { on: jest.fn() };
    window.history.replaceState({}, '', '/');
    jest.resetModules();
    delete window.__opiniChannelBarBound;
    require('../opiniChannelBar');
    [[, onChange]] = window.InstantClick.on.mock.calls;
  });

  afterEach(() => {
    delete window.InstantClick;
  });

  it('opens through button activation and closes with Escape, restoring focus', () => {
    button.click();
    expect(button.getAttribute('aria-expanded')).toBe('true');
    expect(panel.hidden).toBe(false);

    const link = panel.querySelector('a');
    link.focus();
    link.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true }));
    expect(panel.hidden).toBe(true);
    expect(button.getAttribute('aria-expanded')).toBe('false');
    expect(document.activeElement).toBe(button);
  });

  it('marks a channel in Lainnya active across InstantClick navigation', () => {
    button.click();
    window.history.replaceState({}, '', '/t/hiburan/page/2');
    onChange();
    expect(panel.hidden).toBe(true);
    expect(panel.querySelector('[aria-current="page"]')).not.toBeNull();
    expect(button.classList.contains('opini-channel-bar__link--active')).toBe(true);
    expect(button.getAttribute('aria-describedby')).toBe('other-channel');
    expect(document.querySelector('a[href="/"]').hasAttribute('aria-current')).toBe(false);

    window.history.replaceState({}, '', '/');
    onChange();
    expect(button.classList.contains('opini-channel-bar__link--active')).toBe(false);
    expect(button.hasAttribute('aria-describedby')).toBe(false);
  });

  it('keeps the dropdown open while focus moves to a link and closes when focus moves out', () => {
    button.focus();
    button.click();
    panel.querySelector('a').focus();
    expect(panel.hidden).toBe(false);

    document.querySelector('a[href="/"]').focus();
    expect(panel.hidden).toBe(true);
  });
});
