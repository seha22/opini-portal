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

export const ArticleKinds = ({ config, values, onChange }) => {
  const { labels, options, origin } = config;
  const { opiniKind, opiniSources, opiniUnverified, opiniRespondsToId } = values;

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
          aria-describedby="opini-sources-hint"
          onInput={(event) => {
            const sources = event.currentTarget.value;
            onChange({ opiniSources: sources, opiniUnverified: !sources.trim() && opiniUnverified });
          }}
        />
        <p id="opini-sources-hint" className="crayons-field__description">{labels.sources_hint}</p>
      </div>
      {opiniKind === 'fakta' && (
        <label className="opini-kind-editor__unverified">
          <input
            type="checkbox"
            className="crayons-checkbox"
            checked={opiniUnverified}
            disabled={Boolean(opiniSources.trim())}
            onChange={(event) => onChange({ opiniUnverified: event.currentTarget.checked })}
          />
          {labels.unverified}
        </label>
      )}
    </div>
  );
};
