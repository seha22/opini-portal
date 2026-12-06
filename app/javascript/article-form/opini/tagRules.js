/**
 * Aturan tag editor Opini: kanal utama selalu tag PERTAMA di tagList, sisanya tag tambahan.
 * tagList di state ArticleForm tetap berupa string "kanal, tag1, tag2" (format bawaan Forem).
 */

export function parseTagList(tagList) {
  return String(tagList || '')
    .split(',')
    .map((tag) => tag.trim())
    .filter(Boolean);
}

/**
 * Memisahkan tagList menjadi kanal utama dan tag tambahan.
 * Kanal = tag pertama yang termasuk daftar kanal; bila tidak ada, kanal kosong dan semua tag jadi tambahan.
 */
export function splitTags(tagList, channelSlugs) {
  const tags = parseTagList(tagList);
  const channel = tags.find((tag) => channelSlugs.includes(tag)) || '';
  const extras = tags.filter((tag) => tag !== channel);
  return { channel, extras };
}

/** Menyusun tagList: kanal (bila ada) lebih dulu, lalu tag tambahan tanpa duplikat. */
export function composeTagList(channel, extras) {
  const unique = [];
  [channel, ...(extras || [])].forEach((tag) => {
    const name = String(tag || '').trim();
    if (name && !unique.includes(name)) {
      unique.push(name);
    }
  });
  return unique.join(', ');
}
