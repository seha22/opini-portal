import {
  closeWindowModal,
  showWindowModal,
  WINDOW_MODAL_ID,
} from '@utilities/showModal';
import { request } from '@utilities/http';

async function flagUser({ reactableType, category, reactableId, button }) {
  const body = JSON.stringify({
    category,
    reactable_type: reactableType,
    reactable_id: reactableId,
  });

  try {
    const response = await request('/reactions', {
      method: 'POST',
      body,
      credentials: 'same-origin',
    });

    const outcome = await response.json();

    if (outcome.result === 'create' || outcome.result === 'destroy') {
      const flagged = outcome.result === 'create';
      top.addSnackbarItem({
        message: flagged
          ? button.dataset.flagSuccess
          : button.dataset.unflagSuccess,
        addCloseButton: true,
      });
      toggleFlagBtnContent(button, flagged);
    } else {
      top.addSnackbarItem({
        message: button.dataset.actionError,
        addCloseButton: true,
      });
    }
  } catch {
    top.addSnackbarItem({
      message: button.dataset.actionError,
      addCloseButton: true,
    });
  }

  closeModal();
}

function closeModal() {
  closeWindowModal(window.parent.document);
}

function toggleFlagBtnContent(button, flagged) {
  const action = flagged ? 'unflag' : 'flag';
  const title = button.dataset[`${action}Title`];
  button.dataset.modalTitle = title;
  button.dataset.modalContentSelector = `#${action}-user-modal-content`;
  button.classList.toggle('c-btn--destructive', !flagged);
  button.textContent = title;
}

function addModalListeners(button) {
  const modalWindow = window.parent.document;
  const modal = modalWindow.getElementById(WINDOW_MODAL_ID);
  const confirmFlagUserRadio = modalWindow.getElementById(
    'flag-user-radio-input',
  );
  const confirmFlagUserBtn = modalWindow.getElementById(
    'confirm-flag-user-action',
  );
  const confirmUnflagUserBtn = modalWindow.getElementById(
    'confirm-unflag-user-action',
  );
  const reportLink = modalWindow.getElementById('report-inappropriate-content');
  const errorMsg = modal.querySelector('#unselected-radio-error');

  confirmFlagUserBtn?.addEventListener('click', () => {
    const { category, reactableType, userId } = confirmFlagUserBtn.dataset;
    if (confirmFlagUserRadio.checked) {
      errorMsg.innerText = '';
      flagUser({
        category,
        reactableType,
        reactableId: userId,
        button,
      });
    } else {
      errorMsg.textContent = errorMsg.dataset.requiredMessage;
    }
  });

  reportLink?.addEventListener('click', (event) => {
    window.parent.document.location.href = event.target.dataset.reportAbuseLink;
  });

  confirmUnflagUserBtn?.addEventListener('click', () => {
    const { category, reactableType, userId } = confirmUnflagUserBtn.dataset;
    flagUser({
      category,
      reactableType,
      reactableId: userId,
      button,
    });
  });
}

const modalContents = new Map();

/**
 * Helper function to handle finding and caching modal content. Since our Preact modal helper works by duplicating HTML content,
 * and our modals rely on IDs to label form controls, we remove the original hidden content from the DOM to avoid ID conflicts.
 *
 * @param {string} modalContentSelector The CSS selector used to identify the correct modal content
 */
const getModalContents = (modalContentSelector) => {
  if (!modalContents.has(modalContentSelector)) {
    let documentModal = window.parent.document;
    const articleInIframe = documentModal.querySelector('.article-iframe');

    if (articleInIframe) {
      documentModal =
        articleInIframe.contentDocument ||
        articleInIframe.contentWindow.document;
    }

    const modalContentElement =
      documentModal.querySelector(modalContentSelector);
    const modalContent = modalContentElement.innerHTML;

    modalContentElement.remove();
    modalContents.set(modalContentSelector, modalContent);
  }

  return modalContents.get(modalContentSelector);
};

export function toggleFlagUserModal(event) {
  event.preventDefault;
  const button = event.target;
  const { modalTitle, modalSize, modalContentSelector } = button.dataset;
  showWindowModal({
    document: window.parent.document,
    modalContent: getModalContents(modalContentSelector),
    title: modalTitle,
    size: modalSize,
    onOpen: () => addModalListeners(button),
  });
}
