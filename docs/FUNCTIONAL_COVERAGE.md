# Functional Requirement Coverage

| Requirement group | Implemented behaviour |
|---|---|
| FN101-FN107 | Registration, sign-in, password-reset email, editable profile, dietary preferences, allergies and health goal |
| FN201-FN205 | Full pantry create, read, update and delete workflow |
| FN206-FN209 | Camera/gallery selection and mandatory verification/correction form; server AI adapter remains configurable |
| FN210-FN212 | Database-derived fresh/expiring/expired state and low-stock state |
| FN301-FN310 | Recipe catalogue, text/difficulty filters, detail view and serving-scaled quantities |
| FN311-FN313 | Explicit cooking confirmation; no deduction on cancel; atomic deduction on confirmation |
| FN401-FN408 | Health connection state, Health dashboard, manual fallback activity CRUD and disconnect |
| FN501-FN506 | Automatic shortage lines, manual shopping CRUD, purchased state and move-to-pantry |
| FN507-FN509 | Expiry monitoring and visible dashboard alerts based on the user's threshold |

External credentials are intentionally not stored in source control. True Google AI Studio recognition, OpenWeather retrieval, Android Health Connect permissions and native push delivery require their provider keys/consent and can be added behind the existing repository/ViewModel boundaries.
