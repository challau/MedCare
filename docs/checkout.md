# Delivery addresses and Razorpay test checkout

## Try the storefront

1. Run `./preview.sh` in the project root and open [MedCare](http://127.0.0.1:4180).
2. Choose **Sign up** or **Login**. For testing, use a fictional account and address. To save records locally, enable `PREVIEW_PERSIST=true` in `backend/.env` before starting the preview.
3. Add a product, open the cart and choose **Checkout**. Guests can sign in at this step.
4. Select **Add address**. Enter the recipient, ten-digit mobile number, building, optional street or landmark, city, six-digit PIN and state or union territory. Manage saved addresses under **My account → My addresses**.
5. Check the selected address, products, quantities and total. The preview uses free delivery. Razorpay stays disabled until the server has test keys.
6. After configuring test keys, choose **Pay with Razorpay**. Use only test payment details in Razorpay's window. Check a pending transaction in **My account → My orders** before trying again.

[Login](previews/login.png) · [Sign up](previews/signup.png) · [Address form](previews/address.png) · [Checkout](previews/checkout.png)

## Enable test payments

In the Razorpay dashboard, switch to test mode and generate a test key pair. See the [Standard Checkout integration guide](https://razorpay.com/docs/payments/payment-gateway/web-integration/standard/integration-steps/) for the provider workflow and test instructions.

1. In `backend`, copy `.env.example` to `.env` if the file does not exist. Keep existing settings when editing it.
2. In `backend/.env`, set `RAZORPAY_KEY_ID` to the ID beginning with `rzp_test_` and `RAZORPAY_KEY_SECRET` to its secret. Live key IDs are refused. Keep secrets on the server and out of Flutter, screenshots and source control.
3. Enable automatic capture for test payments. MedCare waits for capture before confirming an order. An authorized payment alone leaves the order pending.
4. Stop the preview with Ctrl+C in the terminal running it. Run `npm run preview` in `backend` to reuse the web build, or `./preview.sh` from the project root to rebuild it. Reload the website and log in again. Accounts from a stopped temporary preview must be registered again.

For persistent orders, follow [persistent mode](../README.md#account-api-and-persistent-mode) with a transaction-capable MongoDB replica set or Atlas and a populated medicine collection. Set `COOKIE_SECURE=true` for HTTPS. Serve the compiled app and API together where possible.

## Webhooks

For independent provider notifications, configure a public HTTPS endpoint ending in `/api/payments/webhook` in Razorpay **test mode**. Local loopback addresses cannot receive provider callbacks. Use a separate random webhook secret and save the same value in `backend/.env` as `RAZORPAY_WEBHOOK_SECRET`. Restart the server after changing the secret. See [Razorpay webhook validation and testing](https://razorpay.com/docs/webhooks/validate-test/).

Subscribe to `payment.authorized`, `payment.captured`, `payment.failed` and `order.paid`. The server checks `X-Razorpay-Signature` against the original request bytes. Without a webhook secret, signed notifications are unavailable. Browser verification and **Check status** can still check a payment with the provider.

## API

Use the [account API](api-documentation.md) to authenticate. All paths below follow `/api`. Only the webhook uses a provider signature in place of a customer session. Prices and totals are integer paise in INR.

| Request | Purpose |
| --- | --- |
| `GET /addresses` | List the customer's addresses, most recently updated first. |
| `POST /addresses` | Create an Indian address with `recipient`, `phone`, `line1`, optional `line2`, `city`, `state` and `postalCode`. |
| `PUT /addresses/:id` | Replace the delivery fields. Saved orders retain the original shipping snapshot. |
| `DELETE /addresses/:id` | Delete a saved address. |
| `POST /checkout/quote` | Send `items` containing `sku` and `quantity`. Returns the priced lines, total, delivery fee, `idempotencyKey` and `razorpayAvailable`. |
| `POST /payments/create-order` | Send `items`, `addressId`, `idempotencyKey` and `expectedTotalPaise` from the review step. The server recalculates prices and reserves stock before creating the Razorpay order. |
| `POST /payments/verify` | Submit `razorpay_order_id`, `razorpay_payment_id` and `razorpay_signature`. The server verifies the signature and fetches the payment to check ownership, IDs, amount, currency and capture. |
| `POST /payments/status` | Send the MedCare `orderId` to check a pending payment with Razorpay. |
| `GET /orders/my-orders` | List the customer's latest 50 orders. |
| `GET /orders/:id` | Read one order with its status, items, shipping snapshot and total. |
| `POST /payments/webhook` | Accept signed Razorpay events. Repeated successful notifications cannot charge inventory twice. |

## Inventory and recovery

The server rejects expired, unavailable and prescription-only items at checkout. Multiple submissions for the same pending basket, destination and amount reuse a single reservation. A reservation lasts 15 minutes. The server checks expired reservations every minute and releases unpaid stock after reconciling with Razorpay. A provider outage or unsettled authorization can delay release. A capture after release moves the order to `payment_review` for manual handling.

Run `npm test` in `backend` for isolated API tests. These use a temporary database and simulated provider responses. No provider credentials are required. A real test-mode transaction and webhook delivery require the Razorpay dashboard setup above.
