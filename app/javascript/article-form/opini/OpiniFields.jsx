import { h } from 'preact';
import PropTypes from 'prop-types';
import { TagsField } from '../components/TagsField';
import { formatLabel } from './validation';

/**
 * Bidang tambahan editor Opini (F4). Semua teks berasal dari `labels` (i18n server, kunci
 * views.opini.editor) sehingga komponen ini tidak memuat string UI sendiri.
 */

export const CharCounter = ({ count, max, labels }) => (
  <span
    className={`opini-editor__counter${count > max ? ' opini-editor__counter--over' : ''}`}
    title={formatLabel(labels.counter, { count, max })}
  >
    {count}/{max}
  </span>
);

CharCounter.propTypes = {
  count: PropTypes.number.isRequired,
  max: PropTypes.number.isRequired,
  labels: PropTypes.object.isRequired,
};

/** Kotak teks dengan label, petunjuk, dan penghitung karakter. */
const CountedField = ({
  id,
  name,
  label,
  hint,
  placeholder,
  value,
  max,
  rows,
  labels,
  onChange,
}) => (
  <div className="crayons-field opini-editor__field">
    <div className="opini-editor__field-head">
      <label htmlFor={id} className="crayons-field__label">
        {label}
      </label>
      <CharCounter count={value.length} max={max} labels={labels} />
    </div>
    <textarea
      id={id}
      name={name}
      className="crayons-textfield"
      rows={rows}
      maxLength={max}
      value={value}
      placeholder={placeholder}
      aria-describedby={`${id}-hint`}
      onInput={onChange}
    />
    <p id={`${id}-hint`} className="crayons-field__description">
      {hint}
    </p>
  </div>
);

CountedField.propTypes = {
  id: PropTypes.string.isRequired,
  name: PropTypes.string.isRequired,
  label: PropTypes.string.isRequired,
  hint: PropTypes.string.isRequired,
  placeholder: PropTypes.string,
  value: PropTypes.string.isRequired,
  max: PropTypes.number.isRequired,
  rows: PropTypes.number,
  labels: PropTypes.object.isRequired,
  onChange: PropTypes.func.isRequired,
};

CountedField.defaultProps = { rows: 2, placeholder: '' };

/** Panduan rasio 16:9, pratinjau yang menjaga rasio, dan keterangan/sumber gambar. */
export const OpiniCoverFields = ({ opini, mainImage }) => {
  const { labels, limits, values, onFieldChange } = opini;
  return (
    <div className="opini-editor__cover">
      <p className="opini-editor__cover-hint">{labels.cover_hint}</p>
      {mainImage && (
        <img
          className="opini-editor__cover-preview"
          src={mainImage}
          alt={labels.cover_preview_alt}
          width="640"
          height="360"
        />
      )}
      <CountedField
        id="opini-main-image-caption"
        name="mainImageCaption"
        label={labels.caption_label}
        hint={labels.caption_hint}
        placeholder={labels.caption_placeholder}
        value={values.mainImageCaption}
        max={limits.caption}
        labels={labels}
        onChange={onFieldChange}
      />
    </div>
  );
};

OpiniCoverFields.propTypes = {
  opini: PropTypes.object.isRequired,
  mainImage: PropTypes.string,
};

export const OpiniLeadField = ({ opini }) => {
  const { labels, limits, values, onFieldChange } = opini;
  return (
    <CountedField
      id="opini-lead"
      name="description"
      label={labels.lead_label}
      hint={labels.lead_hint}
      placeholder={labels.lead_placeholder}
      value={values.description}
      max={limits.lead}
      rows={3}
      labels={labels}
      onChange={onFieldChange}
    />
  );
};

OpiniLeadField.propTypes = { opini: PropTypes.object.isRequired };

/** Kanal utama (dropdown wajib untuk terbit) + tag tambahan (maks 3). */
export const OpiniChannelFields = ({ opini, switchHelpContext }) => {
  const { labels, limits, channels, values, onChannelChange, onExtraTagsInput } = opini;
  return (
    <div className="opini-editor__taxonomy">
      <div className="crayons-field opini-editor__field">
        <label htmlFor="opini-channel" className="crayons-field__label">
          {labels.channel_label}
        </label>
        <select
          id="opini-channel"
          name="channel"
          className="crayons-select"
          value={values.channel}
          aria-describedby="opini-channel-hint"
          onChange={(event) => onChannelChange(event.target.value)}
        >
          <option value="">{labels.channel_placeholder}</option>
          {channels.map(({ slug, name }) => (
            <option key={slug} value={slug}>
              {name}
            </option>
          ))}
        </select>
        <p id="opini-channel-hint" className="crayons-field__description">
          {labels.channel_hint}
        </p>
      </div>

      <div className="crayons-field opini-editor__field">
        <span className="crayons-field__label" id="opini-tags-label">
          {labels.tags_label}
        </span>
        <TagsField
          defaultValue={values.extraTagsDefault}
          onInput={onExtraTagsInput}
          switchHelpContext={switchHelpContext}
          maxSelections={limits.extra_tags}
          labelText={labels.tags_label}
          placeholder={formatLabel(labels.tags_placeholder, { count: limits.extra_tags })}
        />
        <p className="crayons-field__description">
          {formatLabel(labels.tags_hint, { count: limits.extra_tags })}
        </p>
      </div>
    </div>
  );
};

OpiniChannelFields.propTypes = {
  opini: PropTypes.object.isRequired,
  switchHelpContext: PropTypes.func,
};

/** Catatan untuk kurator, ditampilkan di panel Opsi Lanjutan. */
export const OpiniCuratorNote = ({ opini }) => {
  const { labels, limits, values, onFieldChange } = opini;
  return (
    <CountedField
      id="opini-curator-note"
      name="curatorNote"
      label={labels.curator_label}
      hint={labels.curator_hint}
      placeholder={labels.curator_placeholder}
      value={values.curatorNote}
      max={limits.curator_note}
      rows={4}
      labels={labels}
      onChange={onFieldChange}
    />
  );
};

OpiniCuratorNote.propTypes = { opini: PropTypes.object.isRequired };

export const OpiniBodyTip = ({ labels }) => (
  <p className="opini-editor__tip">{labels.body_tip}</p>
);

OpiniBodyTip.propTypes = { labels: PropTypes.object.isRequired };
