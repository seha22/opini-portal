import { h, Fragment } from 'preact';
import { useState } from 'preact/hooks';
import PropTypes from 'prop-types';
import {
  parseArticleDate,
  formatScheduleDateTime,
} from '../dateHelpers';
import { Options } from './Options';
import { AiDisclosureModal } from './AiDisclosureModal';
import { reviewButtonLabel, reviewPublishBlocked } from '../opini/reviewState'; // Fork Opini Portal (F7)
import { ButtonNew as Button } from '@crayons';
import { locale } from '@utilities/locale';
import RobotIcon from '@images/robot.svg';

export const EditorActions = ({
  onSaveDraft,
  onPublish,
  onClearChanges,
  published,
  publishedAtDate,
  publishedAtTime,
  schedulingEnabled,
  edited,
  version,
  passedData,
  onConfigChange,
  submitting,
  previewLoading,
  switchHelpContext,
  opini, // Opini Portal (F4): null bila flag :opini_editor mati
  review, // Fork Opini Portal (F7)
}) => {
  const isVersion1 = version === 'v1';
  const isVersion2 = version === 'v2';
  const opiniLabels = opini?.labels;

  if (submitting) {
    return (
      <div className="crayons-article-form__footer flex items-center">
        <Button
          variant="primary"
          onClick={onPublish}
          disabled
        >
          {opiniLabels
            ? opiniLabels[published && isVersion2 ? 'publishing' : 'saving']
            : published && isVersion2
              ? 'Publishing...'
              : `Saving ${isVersion2 ? 'post' : ''}...`}
        </Button>
      </div>
    );
  }

  const now = new Date();
  const publishedAtObj = publishedAtDate
    ? parseArticleDate(`${publishedAtDate} ${publishedAtTime || '00:00'}`)
    : now;
  const schedule = publishedAtObj > now;
  const wasScheduled =
    Boolean(passedData.publishedAtWas) &&
    parseArticleDate(passedData.publishedAtWas) > now;

  // Extract advanced options for footer display
  const { canonicalUrl = '', series = '', publishedAtDate: scheduleDate = '', publishedAtTime: scheduleTime = '' } = passedData;
  const hasAdvancedOptions = canonicalUrl || series || (scheduleDate && scheduleTime && schedule);
  const [optionsModalSignal, setOptionsModalSignal] = useState(0);
  const [isAiModalOpen, setIsAiModalOpen] = useState(false);

  const reopenOptionsModal = () => {
    setOptionsModalSignal((prev) => prev + 1);
  };

  const aiDisclosureLabels = {
    no_ai: 'No AI',
    some_ai: 'Some AI',
    fully_autonomous: 'Fully Autonomous',
  };
  const currentAiLevel = passedData.aiDisclosureLevel;
  const hasAiDisclosure = currentAiLevel && currentAiLevel !== 'not_disclosed';
  const aiLabel = aiDisclosureLabels[currentAiLevel];

  let saveButtonText;
  if (isVersion1) {
    saveButtonText = locale('core.article_form_save_changes');
  } else if (schedule) {
    saveButtonText = locale('core.article_form_schedule');
  } else if (wasScheduled || !published) {
    // if the article was saved as scheduled, and the user clears publishedAt in the post options, the save button text is changed to "Publish"
    // to make it clear that the article is going to be published right away
    saveButtonText = locale('core.article_form_publish');
  } else {
    saveButtonText = locale('core.article_form_save_changes');
  }

  // Fork Opini Portal (F7): penulis yang kena gerbang tinjauan mengajukan, bukan menerbitkan.
  const reviewLabel = reviewButtonLabel(review);
  if (reviewLabel && !isVersion1 && (schedule || wasScheduled || !published)) {
    saveButtonText = reviewLabel;
  }
  const publishBlocked = isVersion2 && reviewPublishBlocked(review);
  const showReviewHint = publishBlocked || (isVersion2 && !published && review?.required);

  return (
    <div
      id="editor-actions"
      className={`crayons-article-form__footer flex items-center gap-2${showReviewHint ? ' opini-review-footer' : ''}`}
      onMouseEnter={switchHelpContext}
    >
      <div className="flex items-center flex-wrap gap-2">
        <Button
          variant="primary"
          onClick={onPublish}
          disabled={previewLoading || publishBlocked}
          onFocus={(event) => switchHelpContext(event, 'editor-actions')}
        >
          {saveButtonText}
        </Button>

        {!(published || isVersion1) && (
          <Button
            variant="secondary"
            onClick={onSaveDraft}
            disabled={previewLoading}
            onFocus={(event) => switchHelpContext(event, 'editor-actions')}
          >
            {opiniLabels ? (
              opiniLabels.save_draft
            ) : (
              <Fragment>
                Save <span className="hidden s:inline">Draft</span>
              </Fragment>
            )}
          </Button>
        )}

        {isVersion2 && passedData?.aiDisclosureEnabled && (
          <>
            <Button
              id="post-ai-disclosure-btn"
              icon={RobotIcon}
              title="AI Disclosure options"
              aria-label="AI Disclosure options"
              disabled={previewLoading}
              onClick={(e) => {
                e.preventDefault();
                setIsAiModalOpen(true);
              }}
            >
              <span className="hidden xl:inline-block ml-1">
                {hasAiDisclosure ? `AI: ${aiLabel}` : 'AI Disclosure'}
              </span>
            </Button>

            <AiDisclosureModal
              currentValue={currentAiLevel || 'not_disclosed'}
              isOpen={isAiModalOpen}
              onClose={() => setIsAiModalOpen(false)}
              onChange={onConfigChange}
            />
          </>
        )}

        {isVersion2 && (
          <Options
            passedData={passedData}
            schedulingEnabled={schedulingEnabled}
            onConfigChange={onConfigChange}
            onSaveDraft={onSaveDraft}
            previewLoading={previewLoading}
            externalOpenSignal={optionsModalSignal}
            onFocus={(event) => switchHelpContext(event, 'editor-actions')}
            opini={opini}
          />
        )}

        {hasAdvancedOptions && isVersion2 && (
          <div className="article-form-footer-pills hidden m:flex items-center gap-2">
            {scheduleDate && scheduleTime && schedule && (
              <button
                type="button"
                className="article-form-footer-pill cursor-pointer"
                title={formatScheduleDateTime(publishedAtObj)}
                onClick={reopenOptionsModal}
              >
                ⏰ Scheduled
              </button>
            )}
            {canonicalUrl && (
              <button
                type="button"
                className="article-form-footer-pill cursor-pointer"
                title={canonicalUrl}
                onClick={reopenOptionsModal}
              >
                🔗 Canonical
              </button>
            )}
            {series && (
              <button
                type="button"
                className="article-form-footer-pill cursor-pointer"
                title={`Series: ${series}`}
                onClick={reopenOptionsModal}
              >
                📚 {series}
              </button>
            )}
          </div>
        )}

        {edited && (
          <Button
            onClick={onClearChanges}
            className="whitespace-nowrap color-base-60 hover:color-accent-danger fs-xs"
            disabled={previewLoading}
            onFocus={(event) => switchHelpContext(event, 'editor-actions')}
          >
            {opiniLabels ? (
              opiniLabels.revert
            ) : (
              <Fragment>
                Revert <span className="hidden s:inline">new changes</span>
              </Fragment>
            )}
          </Button>
        )}
      </div>
      {opiniLabels && (
        <p
          className="opini-editor__draft-status"
          role="status"
          data-testid="opini-draft-status"
        >
          {edited ? opiniLabels.draft_local : opiniLabels.draft_clean}
        </p>
      )}
      {showReviewHint && (
        <p
          className="opini-editor__review-hint"
          data-testid="opini-review-hint"
        >
          {publishBlocked
            ? review.labels.rejected_disabled
            : review.labels.submit_hint}
        </p>
      )}
    </div>
  );
};

EditorActions.propTypes = {
  onSaveDraft: PropTypes.func.isRequired,
  onPublish: PropTypes.func.isRequired,
  published: PropTypes.bool.isRequired,
  publishedAtTime: PropTypes.string.isRequired,
  publishedAtDate: PropTypes.string.isRequired,
  schedulingEnabled: PropTypes.bool, // Kept for backward compatibility but always true now
  edited: PropTypes.bool.isRequired,
  version: PropTypes.string.isRequired,
  onClearChanges: PropTypes.func.isRequired,
  passedData: PropTypes.object.isRequired,
  onConfigChange: PropTypes.func.isRequired,
  submitting: PropTypes.bool.isRequired,
  previewLoading: PropTypes.bool.isRequired,
  opini: PropTypes.object,
  review: PropTypes.object, // Fork Opini Portal (F7)
};

EditorActions.displayName = 'EditorActions';
