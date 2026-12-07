import { h } from 'preact';
import { useState } from 'preact/hooks';
import PropTypes from 'prop-types';
import { getCsrfToken } from '@utilities/getUserDataAndCsrfToken';
import { reviewBannerVisible, formatReviewDate } from './reviewState';
import { formatLabel } from './validation';

const TONES = {
  menunggu_tinjauan: 'info',
  perlu_revisi: 'warning',
  ditolak: 'danger',
};

const Feedback = ({ item, labels }) => {
  const hasReasons = item.reasons?.length > 0;
  if (!hasReasons && !item.note) {
    return null;
  }

  return (
    <div className="opini-review-banner__feedback">
      {hasReasons && (
        <div>
          <strong>{labels.reasons_label}</strong>
          <ul>
            {item.reasons.map((reason) => (
              <li key={reason.code}>{reason.label}</li>
            ))}
          </ul>
        </div>
      )}
      {item.note && (
        <div>
          <strong>{labels.note_label}</strong>
          <p className="opini-review-banner__note">{item.note}</p>
        </div>
      )}
    </div>
  );
};

/**
 * Banner status tinjauan pra-terbit di atas editor (F7b). Menunggu = info (+ Tarik ajuan),
 * Perlu revisi = peringatan dengan catatan + alasan, Ditolak = bahaya + tautan pedoman.
 * Tidak dirender untuk draf yang belum diajukan atau bila flag :opini_review mati.
 */
export const ReviewBanner = ({
  review,
  onWithdrawn = () => window.location.reload(),
}) => {
  const [historyOpen, setHistoryOpen] = useState(false);
  const [withdrawing, setWithdrawing] = useState(false);
  const [error, setError] = useState(null);

  if (!reviewBannerVisible(review)) {
    return null;
  }

  const { labels, status, latest, history = [] } = review;
  const copy = labels.banner[status];

  const withdraw = async () => {
    // eslint-disable-next-line no-alert
    if (!window.confirm(labels.withdraw_confirm)) {
      return;
    }
    setWithdrawing(true);
    setError(null);
    try {
      const response = await fetch(review.withdraw_url, {
        method: 'POST',
        headers: {
          Accept: 'application/json',
          'X-CSRF-Token': getCsrfToken() || window.csrfToken || '',
        },
        credentials: 'same-origin',
      });
      const body = await response.json().catch(() => ({}));
      if (!response.ok || body.ok !== true) {
        setError(body.error || labels.withdraw_failed);
        setWithdrawing(false);
        return;
      }
      onWithdrawn();
    } catch (e) {
      setError(labels.withdraw_failed);
      setWithdrawing(false);
    }
  };

  return (
    <div
      className={`opini-review-banner crayons-notice crayons-notice--${TONES[status]}`}
      role={status === 'ditolak' ? 'alert' : 'status'}
      data-testid="opini-review-banner"
    >
      <p className="opini-review-banner__title">{copy.title}</p>
      <p>{copy.body}</p>

      {latest && <Feedback item={latest} labels={labels} />}

      {status === 'ditolak' && (
        <p>
          <a className="crayons-link crayons-link--brand" href={review.guidelines_url}>{labels.guidelines}</a>
        </p>
      )}

      {error && (
        <p className="opini-review-banner__error" role="alert">
          {error}
        </p>
      )}

      <div className="opini-review-banner__actions">
        {history.length > 0 && (
          <button
            type="button"
            className="crayons-btn crayons-btn--s crayons-btn--ghost"
            aria-expanded={historyOpen}
            onClick={() => setHistoryOpen(!historyOpen)}
          >
            {historyOpen ? labels.history_hide : labels.history_show}
          </button>
        )}
        {status === 'menunggu_tinjauan' && review.withdraw_url && (
          <button
            type="button"
            className="crayons-btn crayons-btn--s crayons-btn--secondary"
            disabled={withdrawing}
            onClick={withdraw}
          >
            {withdrawing ? labels.withdrawing : labels.withdraw}
          </button>
        )}
      </div>

      {historyOpen && (
        <section className="opini-review-banner__history">
          <h3>{labels.history_title}</h3>
          <ol>
            {history.map((item) => (
              <li key={`${item.kind}-${item.at}`}>
                <p>
                  <strong>{item.kind_label}</strong>{' '}
                  <span>
                    {item.by === 'team' ? labels.from_team : labels.from_author}
                  </span>{' '}
                  <span className="fs-s color-base-70">
                    {formatLabel(labels.round, { round: item.round || 1 })}
                    {' · '}
                    {formatReviewDate(item.at)}
                  </span>
                </p>
                <Feedback item={item} labels={labels} />
              </li>
            ))}
          </ol>
        </section>
      )}
    </div>
  );
};

ReviewBanner.propTypes = {
  review: PropTypes.shape({
    status: PropTypes.string,
    labels: PropTypes.object,
    latest: PropTypes.object,
    history: PropTypes.array,
    withdraw_url: PropTypes.string,
    guidelines_url: PropTypes.string,
  }),
  onWithdrawn: PropTypes.func,
};

ReviewBanner.displayName = 'ReviewBanner';
