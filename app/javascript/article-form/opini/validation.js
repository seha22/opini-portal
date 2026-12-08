import { splitTags } from './tagRules';

/** Mem-parse atribut data-opini-editor; mengembalikan null bila kosong/rusak (editor bawaan dipakai). */
export function parseOpiniConfig(raw) {
  if (!raw) {
    return null;
  }
  try {
    const config = JSON.parse(raw);
    if (config && Array.isArray(config.channels) && config.labels && config.limits) {
      return config;
    }
    const review = config?.review?.labels ? config.review : null;
    const kinds = config?.kinds?.labels && config.kinds.options ? config.kinds : null;
    if (review || kinds) {
      return { ...(review && { review }), ...(kinds && { kinds }) };
    }
  } catch (error) {
    // abaikan: kembali ke editor bawaan
  }
  return null;
}

const format = (template, params) =>
  String(template || '').replace(/%\{(\w+)\}/g, (match, key) =>
    key in params ? params[key] : match,
  );

/**
 * Validasi sisi klien sebelum mengirim. Hasil berupa objek ala ErrorList bawaan:
 * { base: [pesan, ...] } atau objek kosong bila lolos. Server tetap memvalidasi ulang.
 *
 * @param {Object} fields title, tagList, mainImageCaption, description, curatorNote
 * @param {Object} config channels, limits, labels dari data-opini-editor
 * @param {Object} options publishing (true saat Terbitkan), requireChannel
 */
export function validateOpiniFields(fields, config, { publishing, requireChannel }) {
  const { labels, limits, channels } = config;
  const messages = [];
  const slugs = channels.map(({ slug }) => slug);
  const { channel, extras } = splitTags(fields.tagList, slugs);
  const length = (value) => String(value || '').length;

  if (publishing && !String(fields.title || '').trim()) {
    messages.push(labels.errors.title_required);
  }
  if (publishing && requireChannel && !channel) {
    messages.push(labels.errors.channel_required);
  }
  // Artikel lama tanpa kanal (requireChannel=false) boleh punya 4 tag biasa; batas tag tambahan
  // berlaku begitu ada kanal atau saat kanal diwajibkan.
  const extrasLimited = channel || (publishing && requireChannel);
  if (extrasLimited && extras.length > limits.extra_tags) {
    messages.push(format(labels.errors.too_many_tags, { count: limits.extra_tags }));
  }
  if (length(fields.mainImageCaption) > limits.caption) {
    messages.push(format(labels.errors.caption_too_long, { max: limits.caption }));
  }
  if (length(fields.description) > limits.lead) {
    messages.push(format(labels.errors.lead_too_long, { max: limits.lead }));
  }
  if (length(fields.curatorNote) > limits.curator_note) {
    messages.push(format(labels.errors.note_too_long, { max: limits.curator_note }));
  }

  return messages.length > 0 ? { base: messages } : {};
}

export { format as formatLabel };
