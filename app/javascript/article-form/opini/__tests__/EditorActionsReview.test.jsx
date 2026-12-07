import { h } from 'preact';
import { render } from '@testing-library/preact';
import '@testing-library/jest-dom';
import { EditorActions } from '../../components/EditorActions';

// Label bawaan editor dikembalikan sebagai kunci agar tes tidak bergantung pada terjemahan.
jest.mock('@utilities/locale', () => ({ locale: (key) => key }));

// Fork Opini Portal (F7b): label tombol utama dan penjelasan saat gerbang tinjauan aktif.
const reviewLabels = {
  submit_label: 'Ajukan untuk Ditinjau',
  resubmit_label: 'Ajukan ulang',
  submit_hint: 'Tulisan pertamamu ditinjau dulu, biasanya dalam 1–2 hari.',
  rejected_disabled: 'Tulisan ini ditolak tim kurasi.',
};

const renderActions = ({ review, published = false, opini } = {}) =>
  render(
    <EditorActions
      onSaveDraft={jest.fn()}
      onPublish={jest.fn()}
      onClearChanges={jest.fn()}
      published={published}
      publishedAtDate=""
      publishedAtTime=""
      schedulingEnabled
      edited={false}
      version="v2"
      passedData={{ publishedAtDate: '', publishedAtTime: '', canonicalUrl: '', series: '' }}
      onConfigChange={jest.fn()}
      submitting={false}
      previewLoading={false}
      switchHelpContext={jest.fn()}
      opini={
        opini === undefined
          ? {
              labels: { save_draft: 'Simpan draf', revert: 'Batalkan', draft_clean: '', draft_local: '' },
            }
          : opini
      }
      review={review && { ...review, labels: reviewLabels }}
    />,
  );

describe('<EditorActions /> with the review gate', () => {
  beforeEach(() => {
    window.I18n = { t: jest.fn((key) => key) };
  });

  it('keeps the stock publish label when no review data is present', () => {
    const { queryByText, getByText } = renderActions({ opini: null });

    expect(getByText('core.article_form_publish')).toBeInTheDocument();
    expect(queryByText('Ajukan untuk Ditinjau')).toBeNull();
  });

  it('keeps the stock label when the writer is not gated', () => {
    const { getByText } = renderActions({ review: { required: false, status: 'draf' } });

    expect(getByText('core.article_form_publish')).toBeInTheDocument();
  });

  it('asks to submit for review with the helper text for a gated writer', () => {
    const { getByRole, getByText } = renderActions({ review: { required: true, status: 'draf' } });

    expect(getByRole('button', { name: 'Ajukan untuk Ditinjau' })).toBeEnabled();
    expect(getByText(reviewLabels.submit_hint)).toBeInTheDocument();
  });

  it('asks to resubmit once a revision was requested', () => {
    const { getByRole } = renderActions({ review: { required: true, status: 'perlu_revisi' } });

    expect(getByRole('button', { name: 'Ajukan ulang' })).toBeInTheDocument();
  });

  it('keeps the review action when the F4 fields are off', () => {
    const { getByRole } = renderActions({ opini: null, review: { required: true, status: 'draf' } });

    expect(getByRole('button', { name: 'Ajukan untuk Ditinjau' })).toBeEnabled();
  });

  it('disables publishing and explains why when the post was rejected', () => {
    const { getByRole, getByText, queryByText } = renderActions({
      review: { required: true, status: 'ditolak' },
    });

    expect(getByRole('button', { name: 'Ajukan untuk Ditinjau' })).toBeDisabled();
    expect(getByText(reviewLabels.rejected_disabled)).toBeInTheDocument();
    expect(queryByText(reviewLabels.submit_hint)).toBeNull();
  });

  it('does not touch the label of an already published post', () => {
    const { getByText, queryByText } = renderActions({
      review: { required: false, status: 'terbit' },
      published: true,
    });

    expect(getByText('core.article_form_save_changes')).toBeInTheDocument();
    expect(queryByText('Ajukan untuk Ditinjau')).toBeNull();
  });
});
