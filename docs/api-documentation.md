# MedCare account API

The local base URL is `http://127.0.0.1:4180/api`. Run `./preview.sh` from the repository root. With `PREVIEW_PERSIST=true` in `backend/.env`, accounts survive restarts. The signing key changes each time, so log in again to start a new session. Use test data only.

## Run the account flow

Import [the Postman collection](medcare.postman_collection.json) and run the entire collection in order. It creates one customer with random test credentials, updates the profile, checks permission denials, signs out, changes the password and ends the last session. It uses temporary variables, so individual requests depend on previous requests in the same run.

Alternatively, run the collection from the project root with the preview running in another terminal.

```sh
npx --yes newman@6.2.3 run docs/medcare.postman_collection.json
```

## Routes

Use `Content-Type: application/json` for requests with a body. Account request bodies can be up to 12 KiB. Send `Authorization: Bearer <token>` on protected routes from API clients. The website sends `X-MedCare-Client: web` and uses an HttpOnly, SameSite=Strict cookie scoped to `/api`. Web session responses omit the token. See [checkout routes](checkout.md) for addresses, payments and orders.

| Method | Path after `/api` | Access | Request and success |
| --- | --- | --- | --- |
| GET | `/health` | Public | 200 with database readiness, 503 when disconnected |
| GET | `/catalog` | Public | 200 with `preview` and `products` |
| POST | `/auth/register` | Public | Provide `name`, `email`, `password` and optional `phone`. Returns 201 with a customer session |
| POST | `/auth/login` | Public | Provide `email` and `password`. Returns 200 with a session |
| GET | `/auth/session` | Optional | Returns 200 with `user` or `null` when signed out |
| GET | `/auth/me` | Signed in | Returns 200 with `user` |
| POST | `/auth/logout` | Signed in | No body. Returns 204 after revoking this session |
| POST | `/auth/change-password` | Signed in | Provide `currentPassword` and a different `newPassword`. Returns 204 and signs out every device |
| GET | `/users/profile` | Signed in | Returns 200 with `user` |
| PUT | `/users/profile` | Signed in | Provide `name`, `phone` or both. Use `null` to clear the phone. Returns 200 with the updated `user` |
| GET | `/admin/me` | Administrator | Returns 200 with `user` after checking the current database role |

Names are trimmed and must contain 2–80 characters. Email addresses are trimmed and lowercased. Phone numbers accept 8–15 digits with an optional leading plus sign and no leading zero. The API rejects extra fields. Email and role changes are unavailable through profile updates.

New passwords must contain at least 15 Unicode code points with at least one non-space character and fit in 72 UTF-8 bytes. Passwords are never trimmed. The API rejects NUL characters and invalid surrogate sequences. The minimum follows the [OWASP authentication guidance](https://cheatsheetseries.owasp.org/cheatsheets/Authentication_Cheat_Sheet.html#implement-proper-password-strength-controls). The byte limit follows the [bcrypt input guidance](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html#bcrypt).

## Session response

Registration and login for bearer clients return a token, its lifetime in seconds and the public profile. The following values are illustrative.

```json
{
  "token": "<signed access token>",
  "expiresIn": 3600,
  "user": {
    "id": "66c76be08f15d7293af24017",
    "name": "Sample Customer",
    "email": "customer@example.test",
    "phone": null,
    "role": "customer",
    "createdAt": "2026-12-19T00:00:00.000Z"
  }
}
```

A user may have five sessions. Starting a sixth retires the oldest. After expiration, revocation or password change, sign in again. The backend omits password hashes and session IDs from all profile responses.

## Errors

The response includes an `error` message. Validation errors also include a `fields` array of objects with `field` and `message`.

| HTTP | Meaning |
| --- | --- |
| 400 | Input failed validation or the JSON body was malformed |
| 401 | Invalid credentials, missing token, disabled account, expired or revoked session |
| 403 | Insufficient permissions or incorrect current password during a password change |
| 409 | Email already in use |
| 413 / 415 | Request too large, unsupported encoding or incorrect content type |
| 429 | Request limit reached. Check the `Retry-After` header |
| 500 | Unexpected server error |

The local API allows 120 requests per IP per minute. Registration has an additional limit of 10 attempts per IP in 15 minutes. Login and authenticated password changes share a separate limit of 10 failed attempts per IP in 15 minutes. These counters live in the current server process.
