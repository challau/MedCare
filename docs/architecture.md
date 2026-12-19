# MedCare architecture

## Runtime

Express serves Flutter Web and its same-origin REST API. Dio handles catalog, session, address, order and payment requests. Riverpod coordinates display state. Shared Preferences stores the selected city and separate guest and account baskets. The browser stores the web session in an HttpOnly cookie. Flutter restores the profile from `/api/auth/session` after a reload.

The two server launch modes share the same Express application.

| Command in `backend` | Data | Signing key |
| --- | --- | --- |
| `npm run preview` | Local MongoDB with sample products. `PREVIEW_PERSIST=true` reuses the same database across restarts. | Random per process, so sign in again after a restart |
| `npm start` | The configured MongoDB database, no fixtures inserted | Required `JWT_SECRET` from the server environment |

## Account flow

1. [Routes](../backend/src/auth/routes.js) set request limits and cache controls. JSON parsing is scoped to account writes. [Validation](../backend/src/auth/validation.js) normalizes permitted fields before any queries.
2. [Account services](../backend/src/auth/accounts.js) hash passwords with bcrypt at cost 12. Registration writes a customer and the initial session together. Login verifies the password and appends the session only if the account is still active and its password hash has not changed.
3. [JWT handling](../backend/src/auth/tokens.js) uses JOSE with a fixed HS256 algorithm, issuer, audience, subject, session ID, issuance and expiration checks. Tokens contain no contact details or roles. See the [OWASP JWT validation guidance](https://cheatsheetseries.owasp.org/cheatsheets/REST_Security_Cheat_Sheet.html#jwt).
4. [Authentication middleware](../backend/src/middleware/auth.js) checks the signed token and finds an active user with the matching session ID. Administrator routes additionally require the current database role. Session checks read the database on every protected request.
5. Logout removes one session. A password change matches the active session and previous hash in one update, replacing the hash and removing every session ID. All account mutations affect one user document.

## Checkout

The [checkout API](checkout.md) validates the selected address and prices the cart from the medicine collection. A MongoDB transaction reserves stock and saves an order snapshot. The server creates a Razorpay order outside the transaction. Standard Checkout opens on demand in the browser. The backend checks the signed result and captured amount, handles signed webhooks and periodically checks expired reservations. Flutter displays the status returned by the server.

## Operator boundaries

Create administrators only from the [local CLI](../backend/src/create-admin.js) connected to the intended database. It prompts for a new account, hides the password during entry and refuses an existing email. The CLI creates no initial session. An administrator signs in through the same login endpoint as a customer.

For a shared deployment, configure HTTPS, protect the signing key, limit database access and set the exact client origin. Plan a shared rate-limit store and configure proxy handling for the specific deployment. The current limits are local to a single process. Email verification, account recovery, MFA, refresh tokens and a production deployment have not been implemented.
