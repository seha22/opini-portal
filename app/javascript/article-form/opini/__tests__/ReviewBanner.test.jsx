import { h } from 'preact';
import { render, fireEvent, waitFor } from '@testing-library/preact';
import '@testing-library/jest-dom';
import { ReviewBanner } from '../ReviewBanner';
import { reviewButtonLabel, reviewPublishBlocked } from '../reviewState';

const labels = {
  submit_label: 'Ajukan untuk Ditinjau',
  resubmit_label: 'Ajukan ulang',
  submit_hint: 'Tulisan pertamamu ditinjau dulu, biasanya dalam 1–2 hari.',
  rejected_disabled: 'Tulisan ini ditolak tim kurasi.',
  from_team: 'Tim kurasi',
  from_author: 'Kamu',
  note_label: 'Catatan',
  reasons_label: 'Alasan',
  history_show: 'Lihat riwayat',
  history_hide: 'Sembunyikan riwayat',
  history_title: 'Riwayat tinjauan',
  round: 'Putaran %{round}',
  withdraw: 'Tarik ajuan',
  withdrawing: 'Menarik...',
  withdraw_confirm: 'Tarik ajuan ini?',
  withdraw_failed: 'Gagal menarik ajuan.',
  guidelines: 'Baca pedoman komunitas',
  banner: {
    menunggu_tinjauan: { title: 'Menunggu tinjauan', body: 'Sedang menunggu tim kurasi.' },
    perlu_revisi: { title: 'Perlu revisi', body: 'Perbaiki lalu ajukan ulang.' },
    ditolak: { title: 'Ditolak', body: 'Tidak dapat diterbitkan.' },
  },
};

const makeReview = (overrides = {}) => ({
  required: true,
  status: 'draf',
  round: 1,
  latest: null,
  history: [],
  withdraw_url: null,
  guidelines_url: '/code-of-conduct',
  labels,
  ...overrides,
});

const feedback = {
  kind: 'perlu_revisi',
  kind_label: 'Perlu revisi',
  by: 'team',
  round: 1,
  at: '2026-12-07T01:00:00Z',
  reasons: [{ code: 'sumber_kurang', label: 'Tambahkan sumber.' }],
  note: 'Mohon tambahkan sumber data paragraf dua.',
};

describe('<ReviewBanner />', () => {
  it('renders nothing for a draft that has not been submitted', () => {
    const { container } = render(<ReviewBanner review={makeReview()} />);
    expect(container).toBeEmptyDOMElement();
  });

  it('renders nothing without review data', () => {
    const { container } = render(<ReviewBanner review={null} />);
    expect(container).toBeEmptyDOMElement();
  });

  it('shows an info banner while waiting, with the withdraw button', () => {
    const { getByRole, getByText } = render(
      <ReviewBanner
        review={makeReview({
          status: 'menunggu_tinjauan',
          withdraw_url: '/mod/tinjauan/5/tarik',
        })}
      />,
    );
    const banner = getByRole('status');
    expect(banner).toHaveClass('crayons-notice--info');
    expect(getByText('Menunggu tinjauan')).toBeInTheDocument();
    expect(getByText('Tarik ajuan')).toBeInTheDocument();
  });

  it('shows a warning with the note and reasons when a revision is needed', () => {
    const { getByRole, getByText, queryByText } = render(
      <ReviewBanner
        review={makeReview({
          status: 'perlu_revisi',
          latest: feedback,
          history: [feedback],
        })}
      />,
    );
    expect(getByRole('status')).toHaveClass('crayons-notice--warning');
    expect(getByText('Mohon tambahkan sumber data paragraf dua.')).toBeInTheDocument();
    expect(getByText('Tambahkan sumber.')).toBeInTheDocument();
    expect(queryByText('Tarik ajuan')).toBeNull();
  });

  it('shows a danger banner with the guidelines link when rejected', () => {
    const { getByRole, getByText } = render(
      <ReviewBanner
        review={makeReview({
          status: 'ditolak',
          latest: { ...feedback, kind: 'ditolak' },
        })}
      />,
    );
    expect(getByRole('alert')).toHaveClass('crayons-notice--danger');
    expect(getByText('Baca pedoman komunitas')).toHaveAttribute(
      'href',
      '/code-of-conduct',
    );
  });

  it('expands the history and labels reviewer actions as the curation team', () => {
    const history = [
      { ...feedback, kind: 'diajukan', kind_label: 'Diajukan', by: 'author', reasons: [], note: null },
      feedback,
    ];
    const { getByText, queryByText } = render(
      <ReviewBanner
        review={makeReview({ status: 'perlu_revisi', latest: feedback, history })}
      />,
    );
    expect(queryByText('Riwayat tinjauan')).toBeNull();

    fireEvent.click(getByText('Lihat riwayat'));
    expect(getByText('Riwayat tinjauan')).toBeInTheDocument();
    expect(getByText('Sembunyikan riwayat')).toBeInTheDocument();
    expect(getByText('Tim kurasi')).toBeInTheDocument();
  });

  describe('withdrawing', () => {
    const waiting = makeReview({
      status: 'menunggu_tinjauan',
      withdraw_url: '/mod/tinjauan/5/tarik',
    });
    let originalFetch;
    let csrfMeta;

    beforeEach(() => {
      originalFetch = global.fetch;
      window.confirm = jest.fn(() => true);
      csrfMeta = document.createElement('meta');
      csrfMeta.name = 'csrf-token';
      csrfMeta.content = 'token-uji';
      document.head.appendChild(csrfMeta);
    });
    afterEach(() => {
      global.fetch = originalFetch;
      csrfMeta.remove();
    });

    it('posts to the withdraw url with the CSRF token and then calls onWithdrawn', async () => {
      global.fetch = jest.fn(() =>
        Promise.resolve({ ok: true, json: () => Promise.resolve({ ok: true }) }),
      );
      const onWithdrawn = jest.fn();
      const { getByText } = render(
        <ReviewBanner review={waiting} onWithdrawn={onWithdrawn} />,
      );

      fireEvent.click(getByText('Tarik ajuan'));

      await waitFor(() => expect(onWithdrawn).toHaveBeenCalled());
      const [url, options] = global.fetch.mock.calls[0];
      expect(url).toBe('/mod/tinjauan/5/tarik');
      expect(options.method).toBe('POST');
      expect(options.headers.Accept).toBe('application/json');
      expect(options.headers['X-CSRF-Token']).toBe('token-uji');
    });

    it('does nothing when the confirmation is declined', () => {
      window.confirm = jest.fn(() => false);
      global.fetch = jest.fn();
      const { getByText } = render(<ReviewBanner review={waiting} onWithdrawn={jest.fn()} />);

      fireEvent.click(getByText('Tarik ajuan'));

      expect(global.fetch).not.toHaveBeenCalled();
    });

    it('shows the error and re-enables the button when withdrawing fails', async () => {
      global.fetch = jest.fn(() =>
        Promise.resolve({ ok: false, json: () => Promise.resolve({ error: 'Gagal dari server' }) }),
      );
      const onWithdrawn = jest.fn();
      const { getByText, findByText } = render(
        <ReviewBanner review={waiting} onWithdrawn={onWithdrawn} />,
      );

      fireEvent.click(getByText('Tarik ajuan'));

      expect(await findByText('Gagal dari server')).toBeInTheDocument();
      expect(onWithdrawn).not.toHaveBeenCalled();
      expect(getByText('Tarik ajuan')).not.toBeDisabled();
    });

    it('does not reload after a response without confirmation', async () => {
      global.fetch = jest.fn(async () => ({ ok: true, json: async () => ({}) }));
      const onWithdrawn = jest.fn();
      const { getByText, findByRole } = render(
        <ReviewBanner review={waiting} onWithdrawn={onWithdrawn} />,
      );

      fireEvent.click(getByText('Tarik ajuan'));

      expect(await findByRole('alert')).toBeInTheDocument();
      expect(onWithdrawn).not.toHaveBeenCalled();
    });
  });
});

describe('reviewButtonLabel', () => {
  it('is null without review data or when the writer is not gated', () => {
    expect(reviewButtonLabel(null)).toBeNull();
    expect(reviewButtonLabel(makeReview({ required: false }))).toBeNull();
  });

  it('asks to submit for review, and to resubmit after a revision request', () => {
    expect(reviewButtonLabel(makeReview())).toBe('Ajukan untuk Ditinjau');
    expect(reviewButtonLabel(makeReview({ status: 'menunggu_tinjauan' }))).toBe(
      'Ajukan untuk Ditinjau',
    );
    expect(reviewButtonLabel(makeReview({ status: 'perlu_revisi' }))).toBe('Ajukan ulang');
  });
});

describe('reviewPublishBlocked', () => {
  it('blocks publishing only for rejected posts', () => {
    expect(reviewPublishBlocked(null)).toBe(false);
    expect(reviewPublishBlocked(makeReview({ status: 'perlu_revisi' }))).toBe(false);
    expect(reviewPublishBlocked(makeReview({ status: 'ditolak' }))).toBe(true);
  });
});
