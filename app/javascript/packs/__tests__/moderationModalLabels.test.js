import { waitFor } from '@testing-library/dom';
import { request } from '@utilities/http';
import { showWindowModal, WINDOW_MODAL_ID } from '@utilities/showModal';
import { toggleFlagUserModal } from '../toggleUserFlagModal';
import { toggleSuspendUserModal } from '../toggleUserSuspensionModal';
import { toggleUnpublishPostModal } from '../unpublishPostModal';

jest.mock('@utilities/http', () => ({ request: jest.fn() }));
jest.mock('@utilities/showModal', () => ({
  WINDOW_MODAL_ID: 'test-modal',
  closeWindowModal: jest.fn(),
  showWindowModal: jest.fn(),
}));

beforeEach(() => {
  jest.clearAllMocks();
  window.addSnackbarItem = jest.fn();
  document.body.innerHTML = '<iframe id="mod-container"></iframe>';
  showWindowModal.mockImplementation(({ modalContent, onOpen }) => {
    const modal = document.createElement('div');
    modal.id = WINDOW_MODAL_ID;
    modal.innerHTML = modalContent;
    document.body.append(modal);
    onOpen();
  });
});

it('uses the localized title when opening the unpublish dialog', () => {
  document.body.insertAdjacentHTML(
    'beforeend',
    '<div id="unpublish-content"></div>',
  );
  const button = document.createElement('button');
  button.dataset.modalContentSelector = '#unpublish-content';
  button.dataset.modalTitle = 'Batalkan penerbitan';

  toggleUnpublishPostModal({ target: button });

  expect(showWindowModal).toHaveBeenCalledWith(
    expect.objectContaining({ title: 'Batalkan penerbitan' }),
  );
});

it('retains the localized flag button and title after flagging an author', async () => {
  const panel = document.getElementById('mod-container').contentDocument;
  panel.body.innerHTML = `
    <button id="toggle-flag-user-modal" data-modal-content-selector="#flag-user-modal-content"
      data-unflag-title="Batal tandai penulis">Tandai penulis</button>`;
  document.body.insertAdjacentHTML(
    'beforeend',
    `
    <div id="flag-user-modal-content"><input type="radio" id="flag-user-radio-input" checked>
      <button id="confirm-flag-user-action" data-username="penulis"></button>
      <p id="unselected-radio-error"></p></div>`,
  );
  request.mockResolvedValue({ json: async () => ({ result: 'create' }) });

  const button = panel.getElementById('toggle-flag-user-modal');
  toggleFlagUserModal({ target: button });
  document.getElementById('confirm-flag-user-action').click();

  await waitFor(() =>
    expect(button.dataset.modalTitle).toBe('Batal tandai penulis'),
  );
});

it('retains the localized suspension button and title after suspending an author', async () => {
  const panel = document.getElementById('mod-container').contentDocument;
  panel.body.innerHTML = `
    <button id="suspend-user-btn" data-modal-content-selector="#suspend-modal-content"
      data-unsuspend-title="Cabut Penangguhan penulis"
      data-unsuspend-label="Cabut penangguhan penulis">Tangguhkan penulis</button>`;
  document.body.insertAdjacentHTML(
    'beforeend',
    `
    <div id="suspend-modal-content"><textarea id="reason">Alasan</textarea>
      <button id="submit-user-suspend-btn" data-btn-action="suspend" data-reason-selector="#reason"
        data-username="penulis"></button></div>`,
  );
  request.mockResolvedValue({ json: async () => ({ success: true }) });

  const button = panel.getElementById('suspend-user-btn');
  toggleSuspendUserModal({ target: button });
  document.getElementById('submit-user-suspend-btn').click();

  await waitFor(() =>
    expect(button.dataset.modalTitle).toBe('Cabut Penangguhan penulis'),
  );
  expect(button.textContent).toBe('Cabut penangguhan penulis');
});
