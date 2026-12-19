# MedCare

MedCare is a responsive Flutter Web pharmacy storefront with a Node.js API and MongoDB. The site includes sign-up, login, saved Indian delivery addresses, order history and Razorpay checkout in test mode.

[Checkout and Razorpay setup](docs/checkout.md) · [Account API](docs/api-documentation.md) · [Postman collection](docs/medcare.postman_collection.json) · [Data model](docs/database-schema.md) · [Architecture](docs/architecture.md) · [Phase 2 report](docs/phase-2.md)

[Desktop](docs/previews/desktop.png) · [Tablet](docs/previews/tablet.png) · [Mobile](docs/previews/mobile.png) · [Login](docs/previews/login.png) · [Sign up](docs/previews/signup.png) · [Address](docs/previews/address.png) · [Checkout](docs/previews/checkout.png) · [Artwork and prompts](docs/assets.md)

![MedCare storefront with a new male doctor portrait](docs/previews/desktop.png)

## Run locally

Use Node.js 22.9 or newer, npm and Flutter 3.50.3 with Dart 3.14.3. This workspace includes a Flutter SDK under `.local/flutter` that the launcher detects. A fresh checkout needs Flutter on PATH.

On macOS or Linux, run the following from the repository root.

```sh
./preview.sh
```

Open [MedCare](http://127.0.0.1:4180). Stop with Ctrl+C. The launcher checks for missing backend packages, builds Flutter Web with local CanvasKit resources and starts Express. The preview uses a loopback-only MongoDB 8.2.6 replica set. The first run can download a database binary.

To keep local accounts, addresses and orders across restarts, set `PREVIEW_PERSIST=true` in `backend/.env` before signing up. This stores preview data in the Git-ignored `.local/medcare-db` directory and uses database port 27418. Log in again after a restart using the same email and password. An earlier temporary account that was cleared must be registered again. With this setting off or absent, the preview starts a separate temporary database. Use fictional data only.

The equivalent manual steps also work on Windows with Flutter on PATH.

```sh
cd flutter_app
flutter pub get
flutter build web --no-web-resources-cdn --no-wasm-dry-run
cd ../backend
npm ci
npm run preview
```

For Flutter hot reload, keep the API running and use a second terminal in `flutter_app`.

```sh
flutter run -d chrome --web-hostname localhost --web-port 8080 --dart-define=API_URL=http://localhost:4180
```

## What works

- Select **Sign up** or **Login** in the header. Open **My account** to manage addresses, check recent orders or sign out. The API also supports profile changes, password changes and role checks.
- Browse categories, use search suggestions, filter by availability and sort by name or price.
- View product details and manage basket quantities up to the sample stock limit.
- Change the city and keep a separate cart for each account in the same browser. Items added as a guest carry over when signing in.
- Open **Cart → Checkout** to add or select an address, review the total and see the Razorpay option. To start a test payment, follow the [server setup](docs/checkout.md).
- Check a sample PDF, JPG or PNG locally for extension and size up to 5 MB. Only the file name appears in the dialog. Closing it clears the selection.

Products, pricing, stock, packaging, avatars and ratings are illustrative. The city selector prefills new addresses. Use sample files and fictional personal details only. Prescription processing, real payments and fulfillment are unavailable.

## Project layout

| Location | Responsibility |
| --- | --- |
| [flutter_app/lib/core](flutter_app/lib/core) | Riverpod state, Dio client, local preferences and shared components |
| [flutter_app/lib/home](flutter_app/lib/home) | Navigation, responsive hero and shopping sections |
| [flutter_app/lib/shop](flutter_app/lib/shop) | Search results, filters, product cards and dialogs |
| [flutter_app/lib/account](flutter_app/lib/account) | Authentication forms and account controls |
| [flutter_app/lib/checkout](flutter_app/lib/checkout) | Address book, order review, Razorpay Web bridge and order history |
| [flutter_app/assets](flutter_app/assets) | Local WebP images, vector logo and DM Sans |
| [backend/src](backend/src) | Express, JWT sessions, role checks, Mongoose models and local preview data |
| [backend/src/checkout](backend/src/checkout) | Addresses, pricing, inventory reservations, Razorpay and webhooks |
| [backend/tests](backend/tests) and [flutter_app/test](flutter_app/test) | API integration tests, unit tests and responsive widget checks |

## Account API and persistent mode

The [API guide](docs/api-documentation.md) explains the routes, input rules, status codes and Postman collection. Run the collection against the local preview for a complete account test. Express serves the compiled site at the root. Flutter uses the same origin unless you set `API_URL` at build time.

To keep records between restarts, use a dedicated MongoDB database. Payment reservations require transactions, so use a replica set or Atlas for checkout.

1. Stop the preview or choose a different port. If `backend/.env` is missing, copy [backend/.env.example](backend/.env.example) to it. Set `MONGODB_URI` in `backend/.env`. This database is separate from the local preview.
2. Set `JWT_SECRET` to 64 hex characters generated from 32 random bytes. Run `node -p "require('node:crypto').randomBytes(32).toString('hex')"` privately to generate a key. Keep it out of source control and Flutter. Replacing it invalidates existing tokens.
3. In `backend`, run `npm ci` and then `npm start`. The persistent server does not seed sample records. Set `WEB_ORIGIN` if serving the client separately.
4. For an administrator, run `npm run create-admin` in a second terminal in `backend`. Enter an unused email and the other details when prompted. The command refuses to change an existing account.

## Verification

```sh
cd backend
npm test
npm audit
cd ../flutter_app
flutter analyze
flutter test
flutter build web --no-web-resources-cdn --no-wasm-dry-run
```

Jest and Supertest exercise the API against isolated MongoDB instances. Tests never use the configured application database. The web build was checked in Chrome. The generated Android, iOS, macOS and Windows runners have not been built or tested. The default preview is local only.

## Remaining work

Before any public launch, replace all sample data, validate the real catalog and complete the medicine and category APIs, media storage, admin dashboard, protected prescription workflow, refunds and fulfillment. Review pharmacy, clinical and privacy requirements for the intended market before collecting real data. This build accepts only Razorpay test keys.
