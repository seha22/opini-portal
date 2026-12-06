import { h } from 'preact';
import PropTypes from 'prop-types';

export const ErrorList = ({
  errors,
  heading = 'Whoops, something went wrong:',
}) => {
  return (
    <div
      data-testid="error-message"
      className="crayons-notice crayons-notice--danger mb-6"
    >
      <h3 className="fs-l mb-2 fw-bold">{heading}</h3>
      <ul className="list-disc pl-6">
        {Object.keys(errors).flatMap((key) => {
          // Pesan `base` berupa larik (mis. dari validasi Opini) ditampilkan satu per baris.
          if (key === 'base' && Array.isArray(errors[key])) {
            return errors[key].map((message) => (
              <li key={`${key}-${message}`}>{message}</li>
            ));
          }
          return (
            <li key={key}>
              {key === 'base' ? errors[key] : `${key}: ${errors[key]}`}
            </li>
          );
        })}
      </ul>
    </div>
  );
};

ErrorList.propTypes = {
  errors: PropTypes.object.isRequired,
  heading: PropTypes.string,
};

ErrorList.displayName = 'ErrorList';
