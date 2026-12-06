import { h } from 'preact';
import { render } from '@testing-library/preact';
import '@testing-library/jest-dom';
import { ErrorList } from '../ErrorList';

describe('<ErrorList />', () => {
  it('keeps the stock heading and "key: message" format', () => {
    const { getByText } = render(<ErrorList errors={{ title: 'is blank' }} />);
    expect(getByText('Whoops, something went wrong:')).toBeInTheDocument();
    expect(getByText('title: is blank')).toBeInTheDocument();
  });

  it('shows a base string message as is', () => {
    const { getByText } = render(<ErrorList errors={{ base: 'Gagal.' }} />);
    expect(getByText('Gagal.')).toBeInTheDocument();
  });

  it('lists each message of a base array on its own line and accepts a custom heading', () => {
    const { getByText, getAllByRole } = render(
      <ErrorList
        heading="Mohon periksa kembali:"
        errors={{ base: ['Pilih satu kanal utama.', 'Judul wajib diisi.'] }}
      />,
    );
    expect(getByText('Mohon periksa kembali:')).toBeInTheDocument();
    expect(getAllByRole('listitem').map((li) => li.textContent)).toEqual([
      'Pilih satu kanal utama.',
      'Judul wajib diisi.',
    ]);
  });
});
