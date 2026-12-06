import { h } from 'preact';
import { render, fireEvent } from '@testing-library/preact';
import '@testing-library/jest-dom';
import {
  OpiniCoverFields,
  OpiniLeadField,
  OpiniChannelFields,
  OpiniCuratorNote,
  OpiniBodyTip,
} from '../OpiniFields';

// TagsField memakai algolia/fetch; yang diuji di sini hanyalah pengiriman props dari bidang Opini.
jest.mock('../../components/TagsField', () => ({
  TagsField: ({ maxSelections, defaultValue }) => (
    <div
      data-testid="tags-field"
      data-max={maxSelections}
      data-default={defaultValue}
    />
  ),
}));

const labels = {
  cover_hint: 'Pakai gambar rasio 16:9',
  cover_preview_alt: 'Pratinjau gambar sampul',
  caption_label: 'Keterangan / sumber gambar',
  caption_hint: 'Opsional.',
  caption_placeholder: 'Foto: Nama / Sumber',
  counter: '%{count} dari %{max} karakter',
  lead_label: 'Ringkasan / lead singkat',
  lead_hint: 'Opsional lead',
  lead_placeholder: 'Ringkas...',
  channel_label: 'Kanal utama',
  channel_hint: 'Wajib untuk menerbitkan.',
  channel_placeholder: 'Pilih kanal...',
  tags_label: 'Tag tambahan',
  tags_hint: 'Hingga %{count} tag topik selain kanal utama.',
  tags_placeholder: 'Tambahkan hingga %{count} tag...',
  curator_label: 'Catatan untuk kurator',
  curator_hint: 'Hanya terbaca oleh redaksi.',
  curator_placeholder: 'Catatan...',
  body_tip: 'Tips: sertakan sumber data.',
};

const makeOpini = (overrides = {}) => ({
  labels,
  limits: { caption: 200, lead: 200, curator_note: 500, extra_tags: 3 },
  channels: [
    { slug: 'opini', name: 'Opini' },
    { slug: 'ekonomi', name: 'Ekonomi & Bisnis' },
  ],
  values: {
    mainImageCaption: '',
    description: '',
    curatorNote: '',
    channel: '',
    extraTagsDefault: 'umkm',
  },
  onFieldChange: jest.fn(),
  onChannelChange: jest.fn(),
  onExtraTagsInput: jest.fn(),
  ...overrides,
});

describe('<OpiniCoverFields />', () => {
  it('shows the 16:9 guidance and a ratio-preserving preview only when there is a cover', () => {
    const opini = makeOpini();
    const { queryByAltText, getByText, rerender } = render(
      <OpiniCoverFields opini={opini} mainImage={null} />,
    );
    expect(getByText('Pakai gambar rasio 16:9')).toBeInTheDocument();
    expect(queryByAltText('Pratinjau gambar sampul')).toBeNull();

    rerender(<OpiniCoverFields opini={opini} mainImage="https://x.test/a.jpg" />);
    const preview = queryByAltText('Pratinjau gambar sampul');
    expect(preview).toHaveAttribute('src', 'https://x.test/a.jpg');
    expect(preview).toHaveClass('opini-editor__cover-preview');
  });

  it('wires the caption input with a character counter and a 200 character limit', () => {
    const opini = makeOpini({
      values: { ...makeOpini().values, mainImageCaption: 'Foto: Rani' },
    });
    const { getByLabelText, getByText } = render(
      <OpiniCoverFields opini={opini} mainImage={null} />,
    );
    const input = getByLabelText('Keterangan / sumber gambar');
    expect(input).toHaveValue('Foto: Rani');
    expect(input).toHaveAttribute('maxlength', '200');
    expect(input).toHaveAttribute('name', 'mainImageCaption');
    expect(getByText('10/200')).toBeInTheDocument();

    fireEvent.input(input, { target: { value: 'Foto: Rani / Antara' } });
    expect(opini.onFieldChange).toHaveBeenCalledTimes(1);
  });

  it('marks the counter when the text is over the limit', () => {
    const opini = makeOpini({
      values: { ...makeOpini().values, mainImageCaption: 'x'.repeat(205) },
    });
    const { getByText } = render(
      <OpiniCoverFields opini={opini} mainImage={null} />,
    );
    expect(getByText('205/200')).toHaveClass('opini-editor__counter--over');
  });
});

describe('<OpiniLeadField />', () => {
  it('binds the lead to the description field with its own limit', () => {
    const opini = makeOpini();
    const { getByLabelText } = render(<OpiniLeadField opini={opini} />);
    const input = getByLabelText('Ringkasan / lead singkat');
    expect(input).toHaveAttribute('name', 'description');
    expect(input).toHaveAttribute('maxlength', '200');
  });
});

describe('<OpiniChannelFields />', () => {
  it('lists the nine-style channel options plus a placeholder and reports a change', () => {
    const opini = makeOpini();
    const { getByLabelText } = render(<OpiniChannelFields opini={opini} />);
    const select = getByLabelText('Kanal utama');
    const options = Array.from(select.querySelectorAll('option')).map(
      (option) => option.textContent,
    );
    expect(options).toEqual(['Pilih kanal...', 'Opini', 'Ekonomi & Bisnis']);

    fireEvent.change(select, { target: { value: 'ekonomi' } });
    expect(opini.onChannelChange).toHaveBeenCalledWith('ekonomi');
  });

  it('reflects the selected channel and limits extra tags to 3', () => {
    const opini = makeOpini({
      values: { ...makeOpini().values, channel: 'opini' },
    });
    const { getByLabelText, getByTestId } = render(
      <OpiniChannelFields opini={opini} />,
    );
    expect(getByLabelText('Kanal utama')).toHaveValue('opini');
    const tags = getByTestId('tags-field');
    expect(tags).toHaveAttribute('data-max', '3');
    expect(tags).toHaveAttribute('data-default', 'umkm');
  });
});

describe('<OpiniCuratorNote /> and <OpiniBodyTip />', () => {
  it('renders the curator note with a 500 character limit', () => {
    const { getByLabelText } = render(<OpiniCuratorNote opini={makeOpini()} />);
    const input = getByLabelText('Catatan untuk kurator');
    expect(input).toHaveAttribute('name', 'curatorNote');
    expect(input).toHaveAttribute('maxlength', '500');
  });

  it('renders the educational tip above the body', () => {
    const { getByText } = render(<OpiniBodyTip labels={labels} />);
    expect(getByText('Tips: sertakan sumber data.')).toBeInTheDocument();
  });
});
