# Sapir Labs changes to DocuSeal

This is a modified copy of DocuSeal 3.4.1 (https://github.com/docusealco/docuseal, tag `3.4.1`),
licensed under the GNU AGPL v3 with the additional terms in `LICENSE_ADDITIONAL_TERMS`.
The DocuSeal attribution in the interface is kept, as those terms require.

Changes, all on branch `sapir/ht-language`:

| Change | Files |
|---|---|
| Haitian Creole (`ht`) for the signing form | `app/javascript/submission_form/i18n.js` |
| Haitian Creole for the signer-facing server pages, dates and month names | `config/locales/i18n.yml` |
| `ht` is an available locale, falling back to French, then English | `config/application.rb` |
| The signing pages may be framed by the origins in `EMBED_FRAME_ANCESTORS` (unset: unchanged) | `app/controllers/concerns/frameable_form.rb`, `submit_form_controller.rb`, `start_form_controller.rb` |

The Creole text was machine-written and needs review by a native speaker, especially the
electronic signature disclosure wording.

Choose Creole on a signing link with `?lang=ht`, or by a browser whose language is Haitian Creole.
