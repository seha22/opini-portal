import { parseTagList, splitTags, composeTagList } from '../tagRules';

const SLUGS = ['opini', 'ekonomi', 'teknologi'];

describe('tagRules', () => {
  describe('parseTagList', () => {
    it('splits, trims, and drops empties', () => {
      expect(parseTagList(' opini , a,, b ')).toEqual(['opini', 'a', 'b']);
      expect(parseTagList('')).toEqual([]);
      expect(parseTagList(null)).toEqual([]);
    });
  });

  describe('splitTags', () => {
    it('takes the first channel tag as the main channel and the rest as extras', () => {
      expect(splitTags('ekonomi, umkm, pasar', SLUGS)).toEqual({
        channel: 'ekonomi',
        extras: ['umkm', 'pasar'],
      });
    });

    it('finds a channel that is not in first position', () => {
      expect(splitTags('umkm, opini', SLUGS)).toEqual({
        channel: 'opini',
        extras: ['umkm'],
      });
    });

    it('returns an empty channel when no tag is a channel', () => {
      expect(splitTags('umkm, pasar', SLUGS)).toEqual({
        channel: '',
        extras: ['umkm', 'pasar'],
      });
    });
  });

  describe('composeTagList', () => {
    it('puts the channel first', () => {
      expect(composeTagList('opini', ['a', 'b'])).toBe('opini, a, b');
    });

    it('omits an empty channel and removes duplicates', () => {
      expect(composeTagList('', ['a', 'a', 'b'])).toBe('a, b');
      expect(composeTagList('opini', ['opini', 'a'])).toBe('opini, a');
    });
  });
});
