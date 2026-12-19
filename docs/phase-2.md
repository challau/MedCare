# Phase 2 delivery report

## Completed

The backend now has all seven database models, customer registration and login, session revocation, password changes, self-service profile updates, and an admin-only identity check. The local preview uses the new medicine and category models while preserving the existing Flutter response format.

## Files

| Area | Added or updated |
| --- | --- |
| Models | [backend/src/models](../backend/src/models) contains `user.js`, `category.js`, `medicine.js`, `cart.js`, `address.js`, `order.js`, `payment.js`, `fields.js` and `index.js` |
| Account API | [backend/src/auth](../backend/src/auth) contains `accounts.js`, `routes.js`, `tokens.js` and `validation.js` |
| Access and error handling | [backend/src/middleware](../backend/src/middleware) contains `auth.js` and `errors.js` |
| Startup and data | [backend/src](../backend/src) contains updated `app.js`, `server.js`, `preview.js`, `catalog.js`, `fixtures.js` and new `create-admin.js`. The [preview launcher](../preview.sh) checks dependencies before building |
| Dependencies and configuration | [backend](../backend) contains `package.json`, `package-lock.json`, `.env.example` and `jest.config.js` |
| Tests | [backend/tests](../backend/tests) contains `app.test.js`, `auth.test.js`, `models.test.js`, `validation.test.js` and `helpers/database.js` |
| Guides and test collection | [README](../README.md), [architecture](architecture.md), [database](database-schema.md), [API](api-documentation.md), [Postman collection](medcare.postman_collection.json) and this report |

## Commands and results

| Check | Commands or procedure | Observed result |
| --- | --- | --- |
| Dependencies | `npm install bcrypt jose zod`, `npm install -D jest`, `npm ci`, `npm audit` | Clean installation in an isolated copy. Zero reported vulnerabilities with the locked dependencies. The overrides update transitive glob and minimatch versions used by the test runner |
| API and models | `npm test`, `npm test -- --runTestsByPath tests/auth.test.js`, `npm test -- --coverage --coverageProvider=v8` | 27 tests passed in four suites, including a full rerun after the clean install |
| Administrator | `npm run create-admin` and `node src/server.js` against an isolated MongoDB instance | Hidden password entry, duplicate email rejection, login and retained admin access after restart with the same key passed. No user or admin was added to a persistent installation |
| Postman | `npm exec --yes --package=newman@6.2.3 -- newman run` with the collection and an isolated local preview | 13 requests and 18 assertions passed |
| Flutter | `flutter analyze`, `flutter test`, `flutter build web --no-web-resources-cdn --no-wasm-dry-run` | No analysis issues, three tests passed and the web build succeeded |
| Browser | `./preview.sh`, local health check and Playwright in Chrome | Catalog, search results, product details, basket persistence, location selection and local file selection worked |

The test runner uses Node's experimental VM modules option for Jest and ESM. The standalone Newman runner emitted dependency deprecation warnings. Neither runner is part of the production API.

## Configuration and next phases

The [local preview](http://127.0.0.1:4180) requires no credentials. For persistent accounts configure `MONGODB_URI` and `JWT_SECRET` using the [setup guide](../README.md#account-api-and-persistent-mode). Atlas and hosted deployment were not tested.

Phase 3 covers medicine and category CRUD and Cloudinary. Phase 4 connects Flutter authentication screens. Database models for carts, addresses, orders and payments do not enable transactions or checkout in this phase.
