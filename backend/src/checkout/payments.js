import mongoose from 'mongoose';
import { z } from 'zod';
import { Order, Payment } from '../models/index.js';
import { ApiError } from '../middleware/errors.js';
import { readOrder, release } from './orders.js';

const checkoutResult = z.strictObject({
  razorpay_order_id: z.string().regex(/^order_[a-zA-Z0-9]+$/),
  razorpay_payment_id: z.string().regex(/^pay_[a-zA-Z0-9]+$/),
  razorpay_signature: z.string().regex(/^[a-f0-9]{64}$/i),
});

async function applyPayment(record, remote) {
  if (remote.order_id !== record.razorpayOrderId || remote.amount !== record.amountPaise ||
      remote.currency !== record.currency || !/^pay_[a-zA-Z0-9]+$/.test(remote.id)) {
    throw new ApiError(409, 'Payment details do not match the order.');
  }
  if (remote.status === 'authorized') {
    // An authorization can still be captured. Do not invite a second attempt.
    await Payment.updateOne({ _id: record._id, status: { $in: ['pending', 'failed'] } },
      { $set: { status: 'authorized', razorpayPaymentId: remote.id } });
    return;
  }
  if (remote.status === 'failed') {
    // A later retry against the same Razorpay order may still succeed.
    await Payment.updateOne({ _id: record._id, $or: [
      { status: 'pending' }, { status: 'authorized', razorpayPaymentId: remote.id },
    ] }, { $set: { status: 'failed' } });
    return;
  }
  if (remote.status !== 'captured' || remote.captured !== true) return;

  await mongoose.connection.transaction(async (session) => {
    const payment = await Payment.findById(record._id).session(session);
    if (payment.status === 'paid' || payment.status === 'refunded') {
      if (payment.razorpayPaymentId !== remote.id) throw new ApiError(409, 'Payment already recorded.');
      return;
    }
    const order = await Order.findById(payment.order).session(session);
    if (!order || order.totalPaise !== remote.amount) throw new ApiError(409, 'Payment amount mismatch.');
    payment.razorpayPaymentId = remote.id;
    payment.status = 'paid';
    await payment.save({ session });
    // Never promise fulfillment if an expired reservation was already released.
    order.status = order.status === 'pending' ? 'confirmed' : 'payment_review';
    await order.save({ session });
  });
}

export async function verifyCheckout(user, body, gateway) {
  const input = checkoutResult.parse(body);
  const record = await Payment.findOne({ razorpayOrderId: input.razorpay_order_id });
  if (!record || !await Order.exists({ _id: record.order, user })) throw new ApiError(404, 'Order not found.');
  if (!gateway.verifyCheckout(record.razorpayOrderId, input.razorpay_payment_id, input.razorpay_signature)) {
    throw new ApiError(400, 'Invalid payment signature.');
  }
  const remote = await gateway.fetchPayment(input.razorpay_payment_id);
  if (remote.id !== input.razorpay_payment_id) throw new ApiError(409, 'Payment ID mismatch.');
  await applyPayment(record, remote);
  return readOrder(user, record.order, gateway);
}

export async function receiveWebhook(raw, signature, gateway) {
  if (!Buffer.isBuffer(raw) || !gateway.verifyWebhook(raw, signature)) {
    throw new ApiError(400, 'Invalid webhook signature.');
  }
  let event;
  try { event = JSON.parse(raw.toString('utf8')); }
  catch { throw new ApiError(400, 'Invalid webhook data.'); }
  if (!['payment.authorized', 'payment.captured', 'payment.failed', 'order.paid'].includes(event?.event)) return;
  const remote = event.payload?.payment?.entity;
  if (typeof remote?.order_id !== 'string') throw new ApiError(400, 'Missing payment details.');
  const payment = await Payment.findOne({ razorpayOrderId: remote.order_id });
  if (payment) await applyPayment(payment, remote);
}

export async function reconcile(order, gateway) {
  if (order.status !== 'pending') return;
  const payment = await Payment.findOne({ order: order._id });
  if (payment) {
    const { items } = await gateway.listPayments(payment.razorpayOrderId);
    if (!Array.isArray(items)) throw new ApiError(502, 'Unable to check payment.');
    const captured = items.find((p) => p.status === 'captured');
    if (captured) return applyPayment(payment, captured);
    const authorized = items.find((p) => p.status === 'authorized');
    if (authorized) return applyPayment(payment, authorized);
    const failed = items.find((p) => p.status === 'failed' &&
      (payment.status !== 'authorized' || p.id === payment.razorpayPaymentId));
    if (payment.status === 'authorized' && !failed) return;
    if (failed) await applyPayment(payment, failed);
  }
  if (order.reservedUntil <= new Date()) await release(order._id);
}

export async function expireReservations(gateway) {
  const overdue = await Order.find({ status: 'pending', reservedUntil: { $lte: new Date() } })
    .sort({ reservedUntil: 1 }).limit(50);
  for (const order of overdue) {
    try { await reconcile(order, gateway); }
    catch (error) { console.error('Reservation check failed:', error.name); }
  }
}
