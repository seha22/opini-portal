import { h } from 'preact';
import { fireEvent, render } from '@testing-library/preact';
import { useState } from 'preact/hooks';
import '@testing-library/jest-dom';
import { ArticleKinds, articleKindValues } from '../ArticleKinds';
import { parseOpiniConfig } from '../validation';
import { processPayload } from '../../actions';

const config = {
  options: { opini: 'Opini', fakta: 'Fakta' },
  labels: {
    kind: 'Jenis tulisan',
    choose: 'Pilih jenis',
    sources: 'Sumber',
    sources_hint: 'Satu tautan atau rujukan per baris.',
    sources_suggestion: 'Disarankan mencantumkan sumber.',
    unverified: 'Belum terverifikasi',
    remove_origin: 'Hapus tautan',
    origin: 'Menanggapi: %{title}',
  },
  origin: { id: '42', title: '<Tulisan asal>' },
};

it('edits metadata, clears the origin and sends only article values', () => {
  const Harness = () => {
    const [values, setValues] = useState(
      articleKindValues({ ...config, kind: 'fakta', unverified: true }),
    );
    return (
      <div>
        <ArticleKinds
          config={config}
          values={values}
          onChange={(changes) => setValues({ ...values, ...changes })}
        />
        <output>{JSON.stringify(processPayload(values))}</output>
      </div>
    );
  };
  const { getByLabelText, getByText, getByRole, queryByLabelText } = render(
    <Harness />,
  );

  expect(getByText('Menanggapi: <Tulisan asal>')).toBeInTheDocument();
  expect(queryByLabelText('Belum terverifikasi')).toBeNull();
  fireEvent.input(getByLabelText('Sumber'), { target: { value: 'Catatan' } });
  fireEvent.click(getByRole('button', { name: 'Hapus tautan' }));
  expect(JSON.parse(getByRole('status').textContent)).toEqual({
    opiniKind: 'fakta',
    opiniSources: 'Catatan',
    opiniUnverified: false,
    opiniRespondsToId: null,
  });
});

it('passes F12 config through without the F4 editor or with F7 review alone', () => {
  const review = { labels: { submit: 'Ajukan' } };
  expect(parseOpiniConfig(JSON.stringify({ kinds: config }))).toEqual({ kinds: config });
  expect(parseOpiniConfig(JSON.stringify({ review, kinds: config }))).toEqual({ review, kinds: config });
});

it('suggests a source only for facts without an HTTP(S) source line', () => {
  const props = { config, onChange: jest.fn() };
  const values = articleKindValues(config);
  const suggestion = config.labels.sources_suggestion;
  const { getByLabelText, queryByText, rerender } = render(
    <ArticleKinds {...props} values={{ ...values, opiniKind: 'opini' }} />,
  );

  expect(queryByText(suggestion)).toBeNull();
  rerender(<ArticleKinds {...props} values={{ ...values, opiniKind: 'fakta' }} />);
  expect(getByLabelText('Sumber')).toHaveAccessibleDescription(`${config.labels.sources_hint} ${suggestion}`);
  rerender(
    <ArticleKinds
      {...props}
      values={{ ...values, opiniKind: 'fakta', opiniSources: 'Catatan\nhttps://\nhttps://contoh.id/%ZZ' }}
    />,
  );
  expect(queryByText(suggestion)).toBeInTheDocument();
  rerender(
    <ArticleKinds
      {...props}
      values={{ ...values, opiniKind: 'fakta', opiniSources: 'Catatan\n https://contoh.id/data ' }}
    />,
  );
  expect(queryByText(suggestion)).toBeNull();
});

it('honors removal in a locally saved draft and ignores stale origin IDs', () => {
  expect(articleKindValues(config, { opiniRespondsToId: null }).opiniRespondsToId).toBeNull();
  expect(articleKindValues(config, { opiniRespondsToId: '777' }).opiniRespondsToId).toBe('42');
  expect(articleKindValues(null, { opiniKind: 'fakta' })).toEqual({});
});
