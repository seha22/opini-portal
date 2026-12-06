import { parseOpiniConfig, validateOpiniFields } from '../validation';

const config = {
  channels: [
    { slug: 'opini', name: 'Opini' },
    { slug: 'ekonomi', name: 'Ekonomi & Bisnis' },
  ],
  limits: { caption: 200, lead: 200, curator_note: 500, extra_tags: 3 },
  labels: {
    errors: {
      channel_required: 'Pilih satu kanal utama sebelum menerbitkan.',
      title_required: 'Judul tulisan wajib diisi.',
      too_many_tags: 'Tag tambahan maksimal %{count}.',
      caption_too_long: 'Keterangan maksimal %{max} karakter.',
      lead_too_long: 'Ringkasan maksimal %{max} karakter.',
      note_too_long: 'Catatan maksimal %{max} karakter.',
    },
  },
};

const fields = (overrides = {}) => ({
  title: 'Judul',
  tagList: 'opini, a',
  mainImageCaption: '',
  description: '',
  curatorNote: '',
  ...overrides,
});

const run = (overrides, options = {}) =>
  validateOpiniFields(fields(overrides), config, {
    publishing: true,
    requireChannel: true,
    ...options,
  });

describe('parseOpiniConfig', () => {
  it('returns null for empty, broken, or incomplete config', () => {
    expect(parseOpiniConfig(undefined)).toBeNull();
    expect(parseOpiniConfig('')).toBeNull();
    expect(parseOpiniConfig('{bukan json')).toBeNull();
    expect(parseOpiniConfig('{"channels":[]}')).toBeNull();
  });

  it('returns the parsed config when complete', () => {
    expect(parseOpiniConfig(JSON.stringify(config))).toEqual(config);
  });
});

describe('validateOpiniFields', () => {
  it('passes a valid publish', () => {
    expect(run({})).toEqual({});
  });

  it('requires a channel to publish but not to save a draft', () => {
    expect(run({ tagList: 'a, b' })).toEqual({
      base: [config.labels.errors.channel_required],
    });
    expect(run({ tagList: 'a, b' }, { publishing: false })).toEqual({});
  });

  it('skips the channel rule when requireChannel is false (old published article)', () => {
    expect(run({ tagList: 'a' }, { requireChannel: false })).toEqual({});
  });

  it('requires a title only when publishing', () => {
    expect(run({ title: '  ' })).toEqual({
      base: [config.labels.errors.title_required],
    });
    expect(run({ title: '' }, { publishing: false })).toEqual({});
  });

  it('allows up to 3 extra tags and rejects 4', () => {
    expect(run({ tagList: 'opini, a, b, c' })).toEqual({});
    expect(run({ tagList: 'opini, a, b, c, d' })).toEqual({
      base: ['Tag tambahan maksimal 3.'],
    });
  });

  it('does not apply the extra-tag cap to an old published article without a channel', () => {
    expect(
      run({ tagList: 'a, b, c, d' }, { requireChannel: false }),
    ).toEqual({});
    expect(run({ tagList: 'a, b, c, d' }, { publishing: false })).toEqual({});
  });

  it('enforces the length limits of caption, lead and curator note', () => {
    expect(run({ mainImageCaption: 'x'.repeat(200) })).toEqual({});
    expect(run({ mainImageCaption: 'x'.repeat(201) }).base).toEqual([
      'Keterangan maksimal 200 karakter.',
    ]);
    expect(run({ description: 'x'.repeat(201) }).base).toEqual([
      'Ringkasan maksimal 200 karakter.',
    ]);
    expect(run({ curatorNote: 'x'.repeat(501) }).base).toEqual([
      'Catatan maksimal 500 karakter.',
    ]);
  });

  it('collects several problems at once', () => {
    const result = run({ tagList: 'a', mainImageCaption: 'x'.repeat(250) });
    expect(result.base).toHaveLength(2);
  });
});
