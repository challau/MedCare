import { Schema, model } from 'mongoose';
import { integer, options, ref, text } from './fields.js';

const paymentSchema = new Schema({
  order: ref('Order'),
  amountPaise: integer(1),
  currency: { type: String, required: true, default: 'INR', enum: ['INR'] },
  razorpayOrderId: { ...text(128), unique: true },
  razorpayPaymentId: {
    ...text(128),
    required() { return ['paid', 'refunded'].includes(this.status); },
  },
  status: {
    type: String, required: true, default: 'pending',
    enum: ['pending', 'authorized', 'paid', 'failed', 'refunded'],
  },
}, options);
paymentSchema.index({ order: 1, createdAt: -1 });
paymentSchema.index({ razorpayPaymentId: 1 }, {
  unique: true, partialFilterExpression: { razorpayPaymentId: { $type: 'string' } },
});
paymentSchema.index({ order: 1 }, { unique: true, partialFilterExpression: { status: 'paid' } });

export const Payment = model('Payment', paymentSchema);
