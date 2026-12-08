import { h, Component } from 'preact';
import PropTypes from 'prop-types';
import linkState from 'linkstate';
import {
  parseArticleDate,
  formatHHmm,
  formatYYYYMMDD,
} from './dateHelpers';
import { KeyboardShortcuts } from '../shared/components/useKeyboardShortcuts';
import { embedGists, loadPostScribe } from '../utilities/gist';
import { initializePageEmbedFullscreen } from '../utilities/pageEmbedFullscreen';
import {
  submitArticle,
  previewArticle,
  acceptedCoAuthorInvitees,
} from './actions';
import { EditorActions, Form, Header, Help, Preview } from './components';
import { Button, Modal } from '@crayons';
import { locale } from '@utilities/locale';
import {
  noDefaultAltTextRule,
  noEmptyAltTextRule,
  noLevelOneHeadingsRule,
  headingIncrement,
} from '@utilities/markdown/markdownLintCustomRules';
import { getOSKeyboardModifierKeyString } from '@utilities/runtime';
import { parseOpiniConfig, validateOpiniFields } from './opini/validation';
import { composeTagList, parseTagList, splitTags } from './opini/tagRules';
import { ArticleKinds, articleKindValues } from './opini/ArticleKinds'; // Fork Opini Portal (F12)
import { ReviewBanner } from './opini/ReviewBanner'; // Fork Opini Portal (F7)

/*
  Although the state fields: id, description, canonicalUrl, publishedAtDate, publishedAtTime, series, allSeries and
  editing are not used in this file, they are important to the
  editor.
*/

/**
 * Settings for the markdownlint library we use to identify potential accessibility failings in posts
 */
const LINT_OPTIONS = {
  customRules: [
    noDefaultAltTextRule,
    noLevelOneHeadingsRule,
    headingIncrement,
    noEmptyAltTextRule,
  ],
  config: {
    default: false, // disable all default rules
    [noDefaultAltTextRule.names[0]]: true,
    [noLevelOneHeadingsRule.names[0]]: true,
    [headingIncrement.names[0]]: true,
    [noEmptyAltTextRule.names[0]]: true,
  },
};

export class ArticleForm extends Component {
  // Scripts inserted via innerHTML won't execute, so we use this handler to
  // make the Asciinema player work in previews.
  static async handleAsciinemaPreview() {
    const els = Array.from(document.getElementsByClassName('ltag_asciinema'));
    if (els.length === 0) {
      return;
    }
    const postscribe = await loadPostScribe();
    for (let i = 0; i < els.length; i += 1) {
      const el = els[i];
      if (!el.firstElementChild) {
        continue;
      }
      const script = el.removeChild(el.firstElementChild);
      postscribe(el, script.outerHTML);
    }
  }

  static handleAgentSessionPreview() {
    document.querySelectorAll('.ltag-agent-session').forEach(function (embed) {
      if (embed.dataset.bound) return;
      embed.dataset.bound = '1';

      // Tool call expand/collapse
      embed
        .querySelectorAll('.agent-session-tool-toggle')
        .forEach(function (toggle) {
          toggle.addEventListener('click', function () {
            var detail = this.nextElementSibling;
            var isExpanded = this.getAttribute('aria-expanded') === 'true';
            detail.style.display = isExpanded ? 'none' : 'block';
            this.setAttribute('aria-expanded', !isExpanded);
            this.querySelector('.agent-session-chevron').textContent =
              isExpanded ? '\u25B8' : '\u25BE';
          });
        });

      // Collapsible long text
      embed.querySelectorAll('[data-collapsible]').forEach(function (wrapper) {
        var textEl = wrapper.querySelector('.agent-session-text-collapse');
        var btn = wrapper.querySelector('.agent-session-expand-btn');
        if (!textEl || !btn) return;
        if (textEl.scrollHeight <= textEl.clientHeight + 2) {
          btn.style.display = 'none';
          textEl.classList.remove('agent-session-text-collapse');
          return;
        }
        btn.addEventListener('click', function () {
          var expanded = textEl.classList.toggle('expanded');
          btn.textContent = expanded ? 'Show less' : 'Show more';
        });
      });

      // In-transcript fragment links (e.g. an agent's table of contents):
      // expand the collapsed text holding the heading and scroll the embed, not the page
      embed.addEventListener('click', function (event) {
        var link = event.target.closest('a[href^="#agent-session-"]');
        if (!link) return;
        var target = embed.querySelector(
          '[id="' + CSS.escape(link.getAttribute('href').slice(1)) + '"]',
        );
        if (!target) return;
        event.preventDefault();
        var collapsed = target.closest('.agent-session-text-collapse');
        if (collapsed && !collapsed.classList.contains('expanded')) {
          collapsed.classList.add('expanded');
          var expandBtn = collapsed.parentNode.querySelector(
            '.agent-session-expand-btn',
          );
          if (expandBtn) expandBtn.textContent = 'Show less';
        }
        var scroller = embed.querySelector('.agent-session-scroll');
        if (scroller) {
          scroller.scrollTop +=
            target.getBoundingClientRect().top -
            scroller.getBoundingClientRect().top;
        }
      });
    });
  }

  static propTypes = {
    version: PropTypes.string.isRequired,
    article: PropTypes.string.isRequired,
    organizations: PropTypes.string,
    siteLogo: PropTypes.string.isRequired,
    schedulingEnabled: PropTypes.bool, // Kept for backward compatibility but always true now
    coverImageHeight: PropTypes.string.isRequired,
    coverImageCrop: PropTypes.string.isRequired,
    aiAvailable: PropTypes.bool.isRequired,
    aiDisclosureEnabled: PropTypes.bool,
    coAuthorInvitationsEnabled: PropTypes.bool,
    coAuthorInvitations: PropTypes.string,
    coAuthorInvitationsMax: PropTypes.string,
    // Opini Portal (F4): JSON dari data-opini-editor (kosong bila flag :opini_editor mati)
    opiniEditor: PropTypes.string,
  };

  static defaultProps = {
    opiniEditor: null,
    organizations: '[]',
    aiDisclosureEnabled: false,
    coAuthorInvitationsEnabled: false,
    coAuthorInvitations: '[]',
    coAuthorInvitationsMax: '4',
  };

  // Everyone invited or credited through an invitation, as the co-author picker's selection.
  static activeCoAuthorInvitees(invitations) {
    return invitations
      .filter(({ status }) => status !== 'declined')
      .map(({ user }) => user);
  }

  constructor(props) {
    super(props);
    const {
      article,
      version,
      siteLogo,
      schedulingEnabled,
      coverImageHeight,
      coverImageCrop,
      aiAvailable,
      aiDisclosureEnabled,
      coAuthorInvitationsEnabled,
      coAuthorInvitations,
      coAuthorInvitationsMax,
    } = this.props;
    let { organizations } = this.props;
    // Fork Opini Portal (F7): status tinjauan juga tersedia saat bidang tambahan F4 dimatikan.
    const opiniConfig = parseOpiniConfig(this.props.opiniEditor);
    this.opini = opiniConfig?.channels ? opiniConfig : null;
    this.review = opiniConfig?.review;
    this.kinds = opiniConfig?.kinds; // Fork Opini Portal (F12)
    // Kolom khusus editor Opini (keterangan cover, catatan kurator, lead) dikirim terpisah dari data-article.
    this.opiniExtras = this.opini?.article || {};
    this.article = JSON.parse(article);
    this.coAuthorInvitations = JSON.parse(coAuthorInvitations || '[]');
    organizations = organizations ? JSON.parse(organizations) : null;
    this.url = window.location.href;

    const previousContent =
      JSON.parse(
        localStorage.getItem(`editor-${version}-${window.location.href}`),
      ) || {};
    const isLocalstorageNewer =
      new Date(previousContent.updatedAt) > new Date(this.article.updated_at);

    const previousContentState =
      previousContent && isLocalstorageNewer
        ? {
            title: previousContent.title || '',
            tagList: previousContent.tagList || '',
            mainImage: previousContent.mainImage || null,
            bodyMarkdown: previousContent.bodyMarkdown || '',
            videoSourceUrl: previousContent.videoSourceUrl || null,
            edited: true,
            ...(this.opini
              ? {
                  // Salinan lokal lama tanpa kolom Opini: pakai nilai artikel, jangan dikosongkan.
                  mainImageCaption:
                    previousContent.mainImageCaption ??
                    this.opiniExtras.main_image_caption ??
                    '',
                  description:
                    previousContent.description ??
                    this.opiniExtras.description ??
                    '',
                  curatorNote:
                    previousContent.curatorNote ??
                    this.opiniExtras.curator_note ??
                    '',
                }
              : {}),
          }
        : {};

    this.publishedAtTime = '';
    this.publishedAtDate = '';
    this.publishedAtWas = '';

    if (this.article.published_at) {
      this.publishedAtWas = parseArticleDate(this.article.published_at);
      this.publishedAtTime = formatHHmm(this.publishedAtWas);
      this.publishedAtDate = formatYYYYMMDD(this.publishedAtWas);
    }

    this.state = {
      ...articleKindValues(this.kinds, isLocalstorageNewer ? previousContent : {}), // Fork Opini Portal (F12)
      formKey: new Date().toISOString(),
      id: this.article.id || null, // eslint-disable-line react/no-unused-state
      title: this.article.title || '',
      tagList: this.article.cached_tag_list || '',
      // Editor Opini mengisi lead dari artikel (hanya yang ditulis penulis); editor bawaan selalu kosong.
      description: this.opiniExtras.description || '', // eslint-disable-line react/no-unused-state
      // Hanya ada saat editor Opini aktif, agar editor bawaan tidak ikut mengirim/menghapus kolom ini.
      ...(this.opini
        ? {
            mainImageCaption: this.opiniExtras.main_image_caption || '',
            curatorNote: this.opiniExtras.curator_note || '',
          }
        : {}),
      canonicalUrl: this.article.canonical_url || '', // eslint-disable-line react/no-unused-state
      publishedAtTime: this.publishedAtTime,
      publishedAtDate: this.publishedAtDate,
      publishedAtWas: this.publishedAtWas,
      timezone: Intl.DateTimeFormat().resolvedOptions().timeZone || '', // eslint-disable-line react/no-unused-state
      series: this.article.series || '', // eslint-disable-line react/no-unused-state
      allSeries: this.article.all_series || [], // eslint-disable-line react/no-unused-state
      bodyMarkdown: this.article.body_markdown || '',
      published: this.article.published || false,
      schedulingEnabled,
      previewShowing: false,
      previewLoading: false,
      previewResponse: { processed_html: '' },
      submitting: false,
      editing: this.article.id !== null, // eslint-disable-line react/no-unused-state
      mainImage: this.article.main_image || null,
      videoSourceUrl: this.article.video_source_url || null,
      organizations,
      organizationId: this.article.organization_id,
      authorId: this.article.user_id,
      coAuthorIdsList: this.article.co_author_ids_list || '',
      coAuthorsData: this.article.co_authors_data || [],
      coAuthorInvitationsEnabled,
      coAuthorInvitationsMax: parseInt(coAuthorInvitationsMax, 10),
      coAuthorInvitations: this.coAuthorInvitations,
      coAuthorInvitees: ArticleForm.activeCoAuthorInvitees(
        this.coAuthorInvitations,
      ),
      aiDisclosureLevel: this.article.ai_disclosure_level || 'not_disclosed',
      errors: null,
      edited: false,
      updatedAt: this.article.updated_at,
      version,
      siteLogo,
      coverImageHeight,
      coverImageCrop,
      aiAvailable,
      aiDisclosureEnabled:
        aiDisclosureEnabled === true || aiDisclosureEnabled === 'true',
      helpFor: null,
      helpPosition: null,
      isModalOpen: false,
      markdownLintErrors: [],
      ...previousContentState,
    };

    if (this.opini) {
      // Nilai awal kolom tag tambahan (kanal utama tidak termasuk); dihitung ulang saat "batalkan perubahan".
      // Kanal (pilihan dropdown) dan tag tambahan (chip) disimpan terpisah di state agar tag yang diketik
      // tidak berubah menjadi kanal atau hilang saat kanal diganti; tagList selalu hasil gabungan keduanya.
      const initial = splitTags(this.state.tagList, this.opiniSlugs());
      this.state.opiniExtrasDefault = initial.extras.join(', ');
      this.state.opiniChannel = initial.channel;
      this.state.opiniExtras = this.state.opiniExtrasDefault;
      // Artikel lama yang sudah terbit tanpa kanal tidak dipaksa memilih kanal saat disimpan.
      const { channel } = splitTags(this.article.cached_tag_list, this.opiniSlugs());
      this.opiniRequireChannel = !(this.article.published && !channel);
    }
  }

  opiniSlugs = () => this.opini.channels.map(({ slug }) => slug);

  opiniExtrasOf = (tagList) =>
    splitTags(tagList, this.opiniSlugs()).extras.join(', ');

  handleOpiniChannelChange = (channel) => {
    this.setState(({ opiniExtras }) => ({
      opiniChannel: channel,
      tagList: composeTagList(channel, parseTagList(opiniExtras)),
      edited: true,
    }));
  };

  handleOpiniExtraTags = (value) => {
    this.setState(({ opiniChannel }) => ({
      opiniExtras: value,
      tagList: composeTagList(opiniChannel, parseTagList(value)),
    }));
  };

  // Menjalankan validasi klien editor Opini; mengembalikan true bila boleh lanjut kirim.
  passesOpiniValidation = (publishing) => {
    if (!this.opini) {
      return true;
    }
    const errors = validateOpiniFields(this.state, this.opini, {
      publishing,
      requireChannel: this.opiniRequireChannel,
    });
    if (Object.keys(errors).length === 0) {
      return true;
    }
    this.handleArticleError(errors);
    return false;
  };

  componentDidMount() {
    window.addEventListener('beforeunload', this.localStoreContent);
    this.syncEditorStateForAssistant();
  }

  componentWillUnmount() {
    window.removeEventListener('beforeunload', this.localStoreContent);
    delete window.__foremEditorState;
  }

  componentDidUpdate() {
    this.syncEditorStateForAssistant();
    const { previewResponse } = this.state;

    if (previewResponse?.processed_html) {
      embedGists(this.formElement);
      this.constructor.handleAsciinemaPreview();
      this.constructor.handleAgentSessionPreview();
      initializePageEmbedFullscreen(this.formElement);
    }
  }

  syncEditorStateForAssistant = () => {
    const currentState = { ...this.state };
    window.__foremEditorState = {
      id: currentState.id,
      version: currentState.version,
      title: currentState.title,
      tags: currentState.tagList,
      body: currentState.bodyMarkdown,
      published: currentState.published,
      published_at_date: currentState.publishedAtDate,
      published_at_time: currentState.publishedAtTime,
      canonical_url: currentState.canonicalUrl,
      series: currentState.series,
      main_image: currentState.mainImage,
      video_source_url: currentState.videoSourceUrl,
      organization_id: currentState.organizationId,
      ai_disclosure_level: currentState.aiDisclosureLevel,
      preview_showing: currentState.previewShowing,
      errors: currentState.errors,
      markdown_lint_errors: currentState.markdownLintErrors,
    };
  };

  localStoreContent = () => {
    if (sessionStorage.getItem('isSigningOut') === 'true') {
      sessionStorage.removeItem('isSigningOut');
      return;
    }

    const {
      version,
      title,
      tagList,
      mainImage,
      bodyMarkdown,
      videoSourceUrl,
      mainImageCaption,
      description,
      curatorNote,
    } = this.state;
    const updatedAt = new Date();
    localStorage.setItem(
      `editor-${version}-${this.url}`,
      JSON.stringify({
        title,
        tagList,
        mainImage,
        bodyMarkdown,
        videoSourceUrl,
        updatedAt,
        ...articleKindValues(this.kinds, this.state), // Fork Opini Portal (F12)
        // Kolom editor Opini (undefined bila editor bawaan => tidak ikut tersimpan)
        ...(this.opini ? { mainImageCaption, description, curatorNote } : {}),
      }),
    );
  };

  setCommonProps = ({
    previewShowing = false,
    previewLoading = false,
    helpFor = null,
    helpPosition = null,
  }) => {
    return {
      previewShowing,
      previewLoading,
      helpFor,
      helpPosition,
    };
  };

  fetchPreview = (e) => {
    const { previewShowing, bodyMarkdown } = this.state;
    e.preventDefault();
    if (previewShowing) {
      this.setState({
        ...this.setCommonProps({}),
      });
    } else {
      this.showLoadingPreview();
      previewArticle(bodyMarkdown, this.showPreview, this.failedPreview);
    }
  };

  lintMarkdown = () => {
    const options = {
      ...LINT_OPTIONS,
      strings: {
        content: this.state.bodyMarkdown,
      },
    };
    const { content: markdownLintErrors } = window.markdownlint.sync(options);
    this.setState({ markdownLintErrors });
  };

  fetchMarkdownLint = async () => {
    if (!window.markdownlint) {
      const pathDataElement = document.getElementById('markdown-lint-js-path');
      if (!pathDataElement) {
        return;
      }

      // Retrieve the correct fingerprinted URL for the scripts
      const { markdownItJsPath, markdownLintJsPath } = pathDataElement.dataset;

      const markdownItScript = document.createElement('script');
      markdownItScript.setAttribute('src', markdownItJsPath);
      document.body.appendChild(markdownItScript);

      // The markdownlint script needs the first script to have finished loading first
      markdownItScript.addEventListener('load', () => {
        const markdownLintScript = document.createElement('script');
        markdownLintScript.setAttribute('src', markdownLintJsPath);
        document.body.appendChild(markdownLintScript);

        markdownLintScript.addEventListener('load', this.lintMarkdown);
      });
    } else {
      this.lintMarkdown();
    }
  };

  showLoadingPreview = () => {
    this.setState({
      ...this.setCommonProps({
        previewShowing: true,
        previewLoading: true,
      }),
    });
  };

  showPreview = (response) => {
    this.fetchMarkdownLint();
    this.setState({
      ...this.setCommonProps({
        previewShowing: true,
        previewLoading: false,
      }),
      previewResponse: response,
      errors: null,
    });
  };

  handleOrgIdChange = (e) => {
    const nextOrganizationId = e.target.selectedOptions[0].value;
    this.setState((currentState) => {
      if (
        String(currentState.organizationId || '') ===
        String(nextOrganizationId || '')
      ) {
        return { organizationId: nextOrganizationId };
      }

      const acceptedInvitees = acceptedCoAuthorInvitees(
        currentState.coAuthorInvitations,
        currentState.coAuthorInvitees,
      );
      return {
        organizationId: nextOrganizationId,
        coAuthorIdsList: acceptedInvitees.map(({ id }) => id).join(', '),
        coAuthorsData: acceptedInvitees,
      };
    });
  };

  failedPreview = (response) => {
    this.setState({
      ...this.setCommonProps({ previewLoading: false }),
      errors: response,
      submitting: false,
    });
  };

  handleConfigChange = (e) => {
    if (e && typeof e.preventDefault === 'function') {
      e.preventDefault();
    }
    const name = e?.target?.name || e?.name;
    const value = e?.target !== undefined ? e.target.value : e?.value;
    if (name) {
      this.setState((currentState) => {
        if (name === 'coAuthorInvitees' && !currentState.organizationId) {
          const acceptedInvitees = acceptedCoAuthorInvitees(
            currentState.coAuthorInvitations,
            value,
          );
          return {
            coAuthorInvitees: value,
            coAuthorIdsList: acceptedInvitees.map(({ id }) => id).join(', '),
            coAuthorsData: acceptedInvitees,
            edited: true,
          };
        }

        return { [name]: value, edited: true };
      });
    }
  };

  handleMainImageUrlChange = (payload) => {
    const newImage = payload.links[0];
    this.setState({
      mainImage: newImage,
      // Clear video when image is set
      videoSourceUrl: newImage ? null : this.state.videoSourceUrl,
    });
  };

  handleVideoUrlChange = (url) => {
    this.setState({
      videoSourceUrl: url,
      // Clear image when video is set
      mainImage: url ? null : this.state.mainImage,
    });
  };

  removeLocalStorage = () => {
    const { version } = this.state;
    localStorage.removeItem(`editor-${version}-${this.url}`);
    window.removeEventListener('beforeunload', this.localStoreContent);
  };

  onPublish = (e) => {
    e.preventDefault();
    if (!this.passesOpiniValidation(true)) return;
    this.setState({ submitting: true });
    const payload = {
      ...this.state,
      published: true,
    };

    submitArticle({
      payload,
      onSuccess: () => {
        this.removeLocalStorage();
        this.setState({ published: true, submitting: false });
      },
      onError: this.handleArticleError,
    });
  };

  onSaveDraft = (e) => {
    e.preventDefault();
    if (!this.passesOpiniValidation(false)) return;
    this.setState({ submitting: true });
    const payload = {
      ...this.state,
      published: false,
    };

    submitArticle({
      payload,
      onSuccess: () => {
        this.removeLocalStorage();
        this.setState({ published: false, submitting: false });
      },
      onError: this.handleArticleError,
    });
  };

  onClearChanges = (e) => {
    e.preventDefault();
    // eslint-disable-next-line no-alert
    const revert = window.confirm(
      this.opini?.labels.revert_confirm ||
        'Are you sure you want to revert to the previous save?',
    );
    if (!revert && navigator.userAgent !== 'DEV-Native-ios') return;

    this.setState({
      // When the formKey prop changes, it causes the <Form /> component to recreate the DOM nodes that it manages.
      // This permits us to reset the defaultValue for the MentionAutocompleteTextArea component without having to change
      // MentionAutocompleteTextArea component's implementation.
      formKey: new Date().toISOString(),
      title: this.article.title || '',
      tagList: this.article.cached_tag_list || '',
      ...articleKindValues(this.kinds), // Fork Opini Portal (F12)
      description: this.opiniExtras.description || '', // eslint-disable-line react/no-unused-state
      ...(this.opini
        ? {
            mainImageCaption: this.opiniExtras.main_image_caption || '',
            curatorNote: this.opiniExtras.curator_note || '',
            opiniExtrasDefault: this.opiniExtrasOf(
              this.article.cached_tag_list,
            ),
            opiniExtras: this.opiniExtrasOf(this.article.cached_tag_list),
            opiniChannel: splitTags(
              this.article.cached_tag_list,
              this.opiniSlugs(),
            ).channel,
          }
        : {}),
      canonicalUrl: this.article.canonical_url || '', // eslint-disable-line react/no-unused-state
      publishedAtTime: this.publishedAtTime,
      publishedAtDate: this.publishedAtDate,
      publishedAtWas: this.publishedAtWas,
      series: this.article.series || '', // eslint-disable-line react/no-unused-state
      allSeries: this.article.all_series || [], // eslint-disable-line react/no-unused-state
      bodyMarkdown: this.article.body_markdown || '',
      published: this.article.published || false,
      previewShowing: false,
      previewLoading: false,
      previewResponse: '',
      submitting: false,
      editing: this.article.id !== null, // eslint-disable-line react/no-unused-state
      mainImage: this.article.main_image || null,
      organizationId: this.article.organization_id,
      coAuthorIdsList: this.article.co_author_ids_list || '',
      coAuthorsData: this.article.co_authors_data || [],
      coAuthorInvitees: ArticleForm.activeCoAuthorInvitees(
        this.coAuthorInvitations,
      ),
      errors: null,
      edited: false,
      helpFor: null,
      helpPosition: 0,
      isModalOpen: false,
    });
  };

  handleArticleError = (response) => {
    window.scrollTo(0, 0);
    this.setState({
      errors: response,
      submitting: false,
    });
  };

  toggleEdit = () => {
    this.localStoreContent();
    const { edited } = this.state;
    if (edited) return;
    this.setState({
      edited: true,
    });
  };

  showModal = (isModalOpen) => {
    if (this.state.edited) {
      this.setState({
        isModalOpen,
      });
    } else {
      // If the user has not edited the body we send them home
      window.location.href = '/';
    }
  };

  switchHelpContext = (event, override = null) => {
    if (!this.state.previewShowing) {
      const id = override || event.target.id;
      this.setState({
        ...this.setCommonProps({
          helpFor: id,
          helpPosition: event.target.getBoundingClientRect().y,
        }),
      });
    }
  };

  render() {
    const {
      title,
      tagList,
      bodyMarkdown,
      published,
      publishedAtTime,
      publishedAtDate,
      publishedAtWas,
      previewShowing,
      previewLoading,
      previewResponse,
      schedulingEnabled,
      submitting,
      organizations,
      organizationId,
      mainImage,
      errors,
      edited,
      version,
      helpFor,
      helpPosition,
      siteLogo,
      markdownLintErrors,
      formKey,
      coverImageHeight,
      coverImageCrop,
      aiAvailable,
    } = this.state;

    // Opini Portal (F4): objek tunggal untuk komponen editor Opini; null bila flag mati.
    const opini = this.opini
      ? {
          ...this.opini,
          values: {
            mainImageCaption: this.state.mainImageCaption,
            description: this.state.description,
            curatorNote: this.state.curatorNote,
            channel: this.state.opiniChannel,
            extraTagsDefault: this.state.opiniExtrasDefault,
          },
          onFieldChange: this.handleConfigChange,
          onChannelChange: this.handleOpiniChannelChange,
          onExtraTagsInput: this.handleOpiniExtraTags,
        }
      : null;

    return (
      <form
        ref={(element) => {
          this.formElement = element;
        }}
        id="article-form"
        className="crayons-article-form"
        onSubmit={this.onSubmit}
        onInput={this.toggleEdit}
        coverImageHeight={coverImageHeight}
        coverImageCrop={coverImageCrop}
        aria-label="Edit post"
      >
        <Header
          onPreview={this.fetchPreview}
          previewLoading={previewLoading}
          previewShowing={previewShowing}
          organizations={organizations}
          organizationId={organizationId}
          onToggle={this.handleOrgIdChange}
          siteLogo={siteLogo}
          displayModal={() => this.showModal(true)}
          opiniLabels={opini?.labels}
        />

        <span aria-live="polite" className="screen-reader-only">
          {previewLoading ? locale('core.article_form_loading_preview') : null}
          {previewShowing && !previewLoading
            ? locale('core.article_form_preview_loaded')
            : null}
        </span>

        {previewShowing || previewLoading ? (
          <Preview
            previewLoading={previewLoading}
            previewResponse={previewResponse}
            articleState={this.state}
            errors={errors}
            markdownLintErrors={markdownLintErrors}
          />
        ) : (
          <Form
            key={formKey}
            titleDefaultValue={title}
            titleOnChange={linkState(this, 'title')}
            tagsDefaultValue={tagList}
            tagsOnInput={linkState(this, 'tagList')}
            bodyDefaultValue={bodyMarkdown}
            bodyOnChange={linkState(this, 'bodyMarkdown')}
            bodyHasFocus={false}
            version={version}
            mainImage={mainImage}
            onMainImageUrlChange={this.handleMainImageUrlChange}
            errors={errors}
            switchHelpContext={this.switchHelpContext}
            coverImageHeight={coverImageHeight}
            coverImageCrop={coverImageCrop}
            aiAvailable={aiAvailable}
            videoSourceUrl={this.state.videoSourceUrl}
            onVideoUrlChange={this.handleVideoUrlChange}
            coAuthorsData={this.state.coAuthorsData}
            opini={opini}
            // Fork Opini Portal (F12)
            kinds={this.kinds && (
              <ArticleKinds
                config={this.kinds}
                values={this.state}
                onChange={(changes) => this.setState({ ...changes, edited: true })}
              />
            )}
            kindsErrorHeading={this.kinds?.labels.errors_heading}
          >
            {/* Fork Opini Portal (F7): banner di dalam area gulir editor */}
            {this.review && <ReviewBanner review={this.review} />}
          </Form>
        )}

        <Help
          previewShowing={previewShowing}
          helpFor={helpFor}
          helpPosition={helpPosition}
          version={version}
        />
        {this.state.isModalOpen && (
          <Modal
            size="s"
            title="You have unsaved changes"
            onClose={() => this.showModal(false)}
          >
            <p>
              You've made changes to your post. Do you want to navigate to leave
              this page?
            </p>
            <div className="pt-4">
              <Button className="mr-2" variant="danger" url="/" tagName="a">
                Yes, leave the page
              </Button>
              <Button variant="secondary" onClick={() => this.showModal(false)}>
                No, keep editing
              </Button>
            </div>
          </Modal>
        )}

        {/* Fork Opini Portal (F7): teruskan status tinjauan ke tombol utama */}
        <EditorActions
          published={published}
          publishedAtTime={publishedAtTime}
          publishedAtDate={publishedAtDate}
          publishedAtWas={publishedAtWas}
          schedulingEnabled={schedulingEnabled}
          version={version}
          onPublish={this.onPublish}
          onSaveDraft={this.onSaveDraft}
          onClearChanges={this.onClearChanges}
          edited={edited}
          passedData={this.state}
          onConfigChange={this.handleConfigChange}
          submitting={submitting}
          previewLoading={previewLoading}
          switchHelpContext={this.switchHelpContext}
          opini={opini}
          review={this.review}
        />

        <KeyboardShortcuts
          shortcuts={{
            [`${getOSKeyboardModifierKeyString()}+shift+KeyP`]:
              this.fetchPreview,
          }}
        />
      </form>
    );
  }
}
