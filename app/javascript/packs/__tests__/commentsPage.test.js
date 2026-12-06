import '../commentsPage';

it('shows the localized community guidelines acknowledgement on the comment form', () => {
  window.userData = () => ({ checked_code_of_conduct: false });
  document.body.innerHTML =
    '<div id="i18n-translations" data-locale="id"></div><div id="toggle-code-of-conduct-checkbox"></div>';
  document.getElementById('i18n-translations').dataset.translations =
    JSON.stringify({
      id: {
        core: {
          comment_conduct_html:
            'Saya telah membaca <a href="/code-of-conduct">Pedoman Komunitas</a>.',
        },
      },
    });

  window.toggleCodeOfConduct();

  const label = document.querySelector(
    '#toggle-code-of-conduct-checkbox label',
  );
  expect(label.textContent).toBe('Saya telah membaca Pedoman Komunitas.');
  expect(label.querySelector('a').getAttribute('href')).toBe(
    '/code-of-conduct',
  );
});
