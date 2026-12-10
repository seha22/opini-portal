import {
  copyText,
  handleCopy,
  handleClick,
  revealOwnerPrompts,
} from '../opiniArticle';

function renderShare() {
  document.body.innerHTML = `
    <section class="opini-share">
      <button type="button" data-opini-copy-link data-url="https://x.test/a"
        data-copied-text="Tautan disalin" data-failed-text="Gagal"><span>Salin</span></button>
      <p data-opini-copy-status role="status"></p>
    </section>`;
  return document.querySelector('[data-opini-copy-link]');
}

describe('opiniArticle copy link', () => {
  afterEach(() => {
    document.body.innerHTML = '';
    delete document.execCommand;
  });

  it('uses the async clipboard API when available', async () => {
    const writeText = jest.fn().mockResolvedValue();
    expect(await copyText('u', { clipboard: { writeText } })).toBe(true);
    expect(writeText).toHaveBeenCalledWith('u');
  });

  it('falls back to execCommand when the clipboard API is missing', async () => {
    document.execCommand = jest.fn().mockReturnValue(true);
    expect(await copyText('u', {})).toBe(true);
    expect(document.execCommand).toHaveBeenCalledWith('copy');
    expect(document.querySelector('textarea')).toBeNull();
  });

  it('falls back when the clipboard API rejects', async () => {
    document.execCommand = jest.fn().mockReturnValue(true);
    const writeText = jest.fn().mockRejectedValue(new Error('denied'));
    expect(await copyText('u', { clipboard: { writeText } })).toBe(true);
  });

  it('returns false when every method fails', async () => {
    document.execCommand = jest.fn().mockReturnValue(false);
    expect(await copyText('u', {})).toBe(false);
  });

  it('announces success in the aria-live status', async () => {
    const button = renderShare();
    Object.assign(navigator, {
      clipboard: { writeText: jest.fn().mockResolvedValue() },
    });
    expect(await handleCopy(button)).toBe(true);
    expect(document.querySelector('[data-opini-copy-status]').textContent).toBe(
      'Tautan disalin',
    );
  });

  it('announces the failure message when copying fails', async () => {
    const button = renderShare();
    Object.assign(navigator, { clipboard: undefined });
    document.execCommand = jest.fn().mockReturnValue(false);
    expect(await handleCopy(button)).toBe(false);
    expect(document.querySelector('[data-opini-copy-status]').textContent).toBe(
      'Gagal',
    );
  });

  it('announces only in the status of the share block that was clicked (top + bottom)', async () => {
    const block = (name) => `
      <section class="opini-share opini-share--${name}">
        <button type="button" data-opini-copy-link data-url="https://x.test/a"
          data-copied-text="Tautan disalin" data-failed-text="Gagal"><span>Salin</span></button>
        <p data-opini-copy-status role="status"></p>
      </section>`;
    document.body.innerHTML = block('header') + block('footer');
    Object.assign(navigator, {
      clipboard: { writeText: jest.fn().mockResolvedValue() },
    });
    const [top, bottom] = document.querySelectorAll('[data-opini-copy-link]');
    await handleCopy(bottom);
    const [topStatus, bottomStatus] = document.querySelectorAll(
      '[data-opini-copy-status]',
    );
    expect(bottomStatus.textContent).toBe('Tautan disalin');
    expect(topStatus.textContent).toBe('');
    await handleCopy(top);
    expect(topStatus.textContent).toBe('Tautan disalin');
  });

  it('handles delegated clicks on the button only', () => {
    const button = renderShare();
    const inner = button.querySelector('span');
    const prevent = jest.fn();
    handleClick({ target: inner, preventDefault: prevent });
    expect(prevent).toHaveBeenCalled();

    const other = jest.fn();
    handleClick({ target: document.body, preventDefault: other });
    expect(other).not.toHaveBeenCalled();
  });
});

// Fork Opini Portal (UX5, UX-07): ajakan "Lengkapi bio Anda" hanya muncul bagi pemilik profil.
describe('opiniArticle revealOwnerPrompts', () => {
  const prompt = (id) =>
    `<a data-opini-owner-id="${id}" href="/settings/profile" hidden>Lengkapi bio Anda</a>`;

  afterEach(() => {
    document.body.innerHTML = '';
    document.body.removeAttribute('data-user');
  });

  it('shows the prompt when the logged-in user id matches the owner', () => {
    document.body.innerHTML = prompt(7);
    document.body.dataset.user = JSON.stringify({ id: 7 });
    revealOwnerPrompts();
    expect(document.querySelector('a').hidden).toBe(false);
  });

  it('keeps the prompt hidden for another user', () => {
    document.body.innerHTML = prompt(7);
    document.body.dataset.user = JSON.stringify({ id: 8 });
    revealOwnerPrompts();
    expect(document.querySelector('a').hidden).toBe(true);
  });

  it('keeps the prompt hidden for signed-out visitors and bad data', () => {
    document.body.innerHTML = prompt(7);
    revealOwnerPrompts();
    expect(document.querySelector('a').hidden).toBe(true);
    document.body.dataset.user = 'bukan json';
    revealOwnerPrompts();
    expect(document.querySelector('a').hidden).toBe(true);
  });
});
