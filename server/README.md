# Sign analysis API (Phase 17)

`POST /v1/sign-analyses` accepts `multipart/form-data` fields:

| Field | Type | Rule |
| --- | --- | --- |
| `requestId` | text | UUID, echoed in every accepted request response |
| `image` | binary | JPEG, at most 6,000,000 bytes |
| `targetLanguages` | JSON text | `['en']`, `['ja']`, or `['en','ja']` |
| `focusKorean` | text | Optional phrase, at most 80 characters |

The server requires `Authorization: Bearer <gateway credential>`. The credential belongs to a trusted gateway; **never put it in the iPhone app**. The gateway must authenticate app requests before forwarding them and keep the backend private. A single process allows 30 authenticated requests per minute by default. Put a shared limiter at the gateway before running multiple instances. Unauthenticated requests are rejected before the photo body is read. HTTPS is required outside loopback and in production.

The response body is versioned (`schemaVersion: 1`) and includes `requestId`. Success includes `found`, `korean`, `categoryID`, `alternatives`, `uncertain`, `uncertaintyReason`, and requested `localized` language objects with `meaning` and `context`. Errors include `error.code` and `error.message`. Codes: `unauthorized` (401), `rate_limited` (429), `invalid_request` (400), `unsupported_image` (415), `image_too_large` (413), `analysis_unavailable` (503), `invalid_analysis` or `analysis_failed` (502). The current server deliberately returns `analysis_unavailable` until the Phase 18 analyzer adapter is injected.

Environment variables: `SIGN_ANALYSIS_GATEWAY_TOKEN` (at least 32 random characters), `SIGN_ANALYSIS_PORT`, `SIGN_ANALYSIS_HOST`, `SIGN_ANALYSIS_TLS_CERT_PATH`, `SIGN_ANALYSIS_TLS_KEY_PATH`, `AI_PROVIDER_API_KEY` (server only, consumed by the Phase 18 adapter). Production (`NODE_ENV=production`) refuses to start without TLS and an AI key. Local HTTP binds only to loopback. Inject secrets through the deployment secret store; do not commit an environment file. Log records contain only event, request ID, status, error code, and duration; photos and extracted/user text are never logged or stored by this service.

Run `npm run test:server` for the HTTP contract and rejection tests.
