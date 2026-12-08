import { h } from 'preact';
import { useEffect, useRef } from 'preact/hooks';
import PropTypes from 'prop-types';
import { EditorBody } from './EditorBody';
import { Meta } from './Meta';
import { ErrorList } from './ErrorList';
import { OpiniBodyTip } from '../opini/OpiniFields';

export const Form = ({
  titleDefaultValue,
  titleOnChange,
  tagsDefaultValue,
  tagsOnInput,
  bodyDefaultValue,
  bodyOnChange,
  bodyHasFocus,
  version,
  mainImage,
  onMainImageUrlChange,
  switchHelpContext,
  errors,
  coverImageCrop,
  coverImageHeight,
  aiAvailable,
  videoSourceUrl,
  onVideoUrlChange,
  coAuthorsData,
  opini, // Opini Portal (F4): null bila flag :opini_editor mati
  kinds, // Fork Opini Portal (F12)
  kindsErrorHeading, // Fork Opini Portal (F12)
  children, // Fork Opini Portal (F7): banner tinjauan
}) => {
  const contentRef = useRef(null);

  useEffect(() => {
    if (errors) {
      window.scrollTo({ top: 0, behavior: "smooth" });

      if (contentRef.current && contentRef.current.scrollHeight > contentRef.current.clientHeight) {
        contentRef.current.scrollTop = 0;
      }
    }
  }, [errors]);

  return (
    <div className="crayons-article-form__content crayons-card" id="CreatePost_Content" ref={contentRef}>
      {errors && (
        <ErrorList errors={errors} heading={opini?.labels.errors_heading || kindsErrorHeading} />
      )}
      {children}{/* Fork Opini Portal (F7) */}

      {version === 'v2' && (
        <Meta
          titleDefaultValue={titleDefaultValue}
          titleOnChange={titleOnChange}
          tagsDefaultValue={tagsDefaultValue}
          tagsOnInput={tagsOnInput}
          mainImage={mainImage}
          onMainImageUrlChange={onMainImageUrlChange}
          switchHelpContext={switchHelpContext}
          coverImageCrop={coverImageCrop}
          coverImageHeight={coverImageHeight}
          aiAvailable={aiAvailable}
          videoSourceUrl={videoSourceUrl}
          onVideoUrlChange={onVideoUrlChange}
          coAuthorsData={coAuthorsData}
          opini={opini}
        />
      )}

      {kinds}{/* Fork Opini Portal (F12) */}
      {opini && version === 'v2' && <OpiniBodyTip labels={opini.labels} />}

      <EditorBody
        defaultValue={bodyDefaultValue}
        onChange={bodyOnChange}
        hasFocus={bodyHasFocus}
        switchHelpContext={switchHelpContext}
        version={version}
      />
    </div>
  );
};

Form.propTypes = {
  titleDefaultValue: PropTypes.string.isRequired,
  titleOnChange: PropTypes.func.isRequired,
  tagsDefaultValue: PropTypes.string.isRequired,
  tagsOnInput: PropTypes.func.isRequired,
  bodyDefaultValue: PropTypes.string.isRequired,
  bodyOnChange: PropTypes.func.isRequired,
  bodyHasFocus: PropTypes.bool.isRequired,
  version: PropTypes.string.isRequired,
  mainImage: PropTypes.string,
  onMainImageUrlChange: PropTypes.func.isRequired,
  switchHelpContext: PropTypes.func.isRequired,
  errors: PropTypes.object,
  coverImageHeight: PropTypes.string.isRequired,
  coverImageCrop: PropTypes.string.isRequired,
  aiAvailable: PropTypes.bool.isRequired,
  videoSourceUrl: PropTypes.string,
  onVideoUrlChange: PropTypes.func,
  coAuthorsData: PropTypes.array,
  opini: PropTypes.object,
  kinds: PropTypes.node, // Fork Opini Portal (F12)
  kindsErrorHeading: PropTypes.string,
  children: PropTypes.node, // Fork Opini Portal (F7)
};

Form.displayName = 'Form';
