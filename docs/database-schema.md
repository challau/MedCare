# MongoDB data model

The [seven Mongoose models](../backend/src/models) use timestamps, strict schemas and ObjectId references. The API waits for all indexes before accepting requests. The application must check document existence and ownership when using references.

| Model | Purpose and invariants |
| --- | --- |
| [User](../backend/src/models/user.js) | Unique normalized email, display name, optional phone, bcrypt hash, active flag, customer or admin role, and at most five session IDs. Hash and IDs are excluded from normal queries. |
| [Category](../backend/src/models/category.js) | Unique lowercase slug and case-insensitive unique display name. |
| [Medicine](../backend/src/models/medicine.js) | Unique normalized SKU, category reference, name, description, brand, manufacturer, pack, list price, optional discounted price, stock, prescription requirement, expiry and HTTPS image URL or local asset index. Indexed by category and name, text, expiry and creation time. |
| [Cart](../backend/src/models/cart.js) | One cart per user. Each line has its own ID, a distinct medicine reference and a positive integer quantity. Lines contain no prices. |
| [Address](../backend/src/models/address.js) | User reference, recipient, phone and delivery fields. The initial format uses an Indian six-digit PIN. A partial unique index allows at most one default per user. |
| [Order](../backend/src/models/order.js) | User and address references plus a shipping snapshot. Each line preserves its medicine reference, name, SKU, unit price and quantity. The total must equal line amounts plus delivery. A unique key per user prevents duplicate submissions with the same key. |
| [Payment](../backend/src/models/payment.js) | Order reference, amount, currency, provider identifiers and status. Razorpay order and payment IDs are unique when supplied. Only one payment per order may be marked paid at a time. |

All stored monetary amounts are positive integer paise, except the delivery fee which can also be zero. Orders support pending, confirmed, processing, shipped, delivered, cancelled and `payment_review` states. Payment states are pending, authorized, paid, failed and refunded. Fulfillment and refund operations are still pending.

## Storefront compatibility

An empty preview database starts with eight categories and nine medicines. The existing `/api/catalog` endpoint returns up to 100 unexpired, bundled products with category names, integer rupees and image indexes 0–8. Bundled prices must be multiples of 100 paise. Records with only a remote image will be handled by the later medicine API.

If the medicine collection has no records, the endpoint can read the original `previewproducts` collection with an explicit projection. It does not copy, change or delete legacy data. Once any medicine exists, the old collection no longer supplies results.

## Checkout writes

The storefront currently stores baskets in the browser. The server uses medicine records for quotes, validates delivery address ownership and reserves stock atomically when starting payment. The partial unique index on `user` and `checkoutKey` prevents duplicate pending orders for an identical checkout. The `reservedUntil` index supports expiration checks. A paid order whose stock has already been released goes to `payment_review`. See the [checkout guide](checkout.md).
