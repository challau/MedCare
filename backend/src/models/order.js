import { Schema, model } from 'mongoose';
import { deliveryFields } from './address.js';
import { integer, lineFields, options, ref, text, uniqueLines } from './fields.js';

const line = new Schema({
  ...lineFields(), sku: text(60), name: text(160), unitPricePaise: integer(1),
}, { _id: false, strict: 'throw' });

const orderSchema = new Schema({
  user: ref('User'),
  idempotencyKey: text(128),
  reservedUntil: Date,
  checkoutKey: String,
  address: ref('Address'),
  shippingAddress: {
    type: new Schema(deliveryFields(), { _id: false, strict: 'throw' }), required: true,
  },
  items: {
    type: [line], required: true,
    validate: (items) => items.length > 0 && uniqueLines(items),
  },
  currency: { type: String, required: true, default: 'INR', enum: ['INR'] },
  deliveryFeePaise: { ...integer(), default: 0 },
  totalPaise: integer(1),
  status: {
    type: String, required: true, default: 'pending',
    enum: ['pending', 'confirmed', 'processing', 'shipped', 'delivered', 'cancelled', 'payment_review'],
  },
}, options);

// Checkout will supply line snapshots from MongoDB. Guard their internal consistency here.
orderSchema.pre('validate', function () {
  if (!this.items?.length) return;
  const total = this.items.reduce(
    (sum, item) => sum + item?.quantity * item?.unitPricePaise, this.deliveryFeePaise,
  );
  if (total !== this.totalPaise) this.invalidate('totalPaise', 'Total does not match the order lines.');
});
orderSchema.index({ user: 1, idempotencyKey: 1 }, { unique: true });
orderSchema.index({ user: 1, createdAt: -1 });
orderSchema.index({ status: 1, createdAt: -1 });

orderSchema.index({ status: 1, reservedUntil: 1 });
orderSchema.index({ user: 1, checkoutKey: 1 }, {
  unique: true, partialFilterExpression: { status: 'pending', checkoutKey: { $type: 'string' } },
});

export const Order = model('Order', orderSchema);
