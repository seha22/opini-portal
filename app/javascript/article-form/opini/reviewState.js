// Opini Portal (F7b): logika murni status tinjauan pra-terbit untuk editor.
// Data berasal dari `review` pada data-opini-editor (Opini::Review::AuthorPayload); null bila flag mati.

const OPEN_STATUSES = ['menunggu_tinjauan', 'perlu_revisi', 'ditolak'];

/** Label tombol utama bila penulis kena gerbang tinjauan; null = pakai label bawaan editor. */
export function reviewButtonLabel(review) {
  if (!review?.required) {
    return null;
  }
  return review.status === 'perlu_revisi'
    ? review.labels.resubmit_label
    : review.labels.submit_label;
}

/** Tulisan yang ditolak tidak bisa diterbitkan lagi (server juga menolak). */
export function reviewPublishBlocked(review) {
  return review?.status === 'ditolak';
}

/** Status yang menampilkan banner di atas editor. */
export function reviewBannerVisible(review) {
  return Boolean(review) && OPEN_STATUSES.includes(review.status);
}

export function formatReviewDate(iso) {
  const date = new Date(iso);
  return Number.isNaN(date.getTime())
    ? ''
    : date.toLocaleDateString(document.documentElement.lang || 'id', {
        day: 'numeric',
        month: 'short',
        year: 'numeric',
      });
}
