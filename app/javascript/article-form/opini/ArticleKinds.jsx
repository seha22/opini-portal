import { h } from 'preact';

export function articleKindValues(config, saved = {}) {
  if (!config) return {};

  const originId = config.origin?.id ?? null;
  return {
    opiniKind: saved.opiniKind ?? config.kind ?? '',
    opiniSources: saved.opiniSources ?? config.sources ?? '',
    opiniUnverified: saved.opiniUnverified ?? Boolean(config.unverified),
    opiniRespondsToId: saved.opiniRespondsToId === null ? null : originId,
  };
}

function hasSourceLink(sources) {
  return sources.split(/\r?\n/).some((line) => {
    const source = line.trim();
    if (!/^https?:\/\/(?!\/)[!-~]+$/i.test(source) || /\\|%(?![a-f0-9]{2})/i.test(source)) {
      return false;
    }

    try {
      return Boolean(new URL(source).hostname);
    } catch {
      return false;
    }
  });
}

export const ArticleKinds = ({ config, values, onChange }) => {
  const { labels, options, origin } = config;
  const { opiniKind, opiniSources, opiniUnverified, opiniRespondsToId } = values;
  const showSourceSuggestion =
    opiniKind === 'fakta' && labels.sources_suggestion && !hasSourceLink(opiniSources);

  return (
    <div className="opini-kind-editor text-padding">
      {opiniRespondsToId && (
        <div className="opini-kind-editor__origin">
          <span>
            {origin.title
              ? labels.origin.replace('%{title}', () => origin.title)
              : labels.unavailable_origin}
          </span>
          <button
            type="button"
            className="crayons-btn crayons-btn--ghost crayons-btn--s"
            onClick={() => onChange({ opiniRespondsToId: null })}
          >
            {labels.remove_origin}
          </button>
        </div>
      )}
      <div className="crayons-field">
        <label className="crayons-field__label" htmlFor="opini-kind">
          {labels.kind}
        </label>
        <select
          id="opini-kind"
          className="crayons-select"
          value={opiniKind}
          aria-describedby="opini-kind-hint"
          onChange={(event) => {
            const kind = event.currentTarget.value;
            onChange({ opiniKind: kind, opiniUnverified: kind === 'fakta' && opiniUnverified });
          }}
        >
          <option value="">{labels.choose}</option>
          {Object.entries(options).map(([kind, label]) => (
            <option key={kind} value={kind}>{label}</option>
          ))}
        </select>
        <p id="opini-kind-hint" className="crayons-field__description">{labels.kind_hint}</p>
      </div>
      <div className="crayons-field">
        <label className="crayons-field__label" htmlFor="opini-sources">
          {labels.sources}
        </label>
        <textarea
          id="opini-sources"
          className="crayons-textfield"
          rows={3}
          value={opiniSources}
          aria-describedby={showSourceSuggestion
            ? 'opini-sources-hint opini-sources-suggestion'
            : 'opini-sources-hint'}
          onInput={(event) => {
            const sources = event.currentTarget.value;
            onChange({ opiniSources: sources, opiniUnverified: !sources.trim() && opiniUnverified });
          }}
        />
        <p id="opini-sources-hint" className="crayons-field__description">{labels.sources_hint}</p>
        {showSourceSuggestion && (
          <p id="opini-sources-suggestion" className="crayons-field__description" aria-live="polite">
            {labels.sources_suggestion}
          </p>
        )}
      </div>
    </div>
  );
};
