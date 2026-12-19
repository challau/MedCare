import { randomUUID, createHash } from 'node:crypto';
import { isDeepStrictEqual } from 'node:util';
import mongoose from 'mongoose';
import { z } from 'zod';
import { Address, Medicine, Order, Payment } from '../models/index.js';
import { ApiError } from '../middleware/errors.js';
import { delivery, objectId } from './addresses.js';

const items = z.array(z.strictObject({
  sku: z.string().regex(/^[A-Z0-9_-]{1,60}$/), quantity: z.number().int().min(1),
})).min(1).max(100).refine((rows) => new Set(rows.map((r) => r.sku)).size === rows.length,
  'Each product must appear only once.').transform((rows) => rows.sort((a, b) => a.sku.localeCompare(b.sku)));

export const basketInput = z.strictObject({ items });
export const checkoutInput = z.strictObject({
  items, addressId: objectId, idempotencyKey: z.uuid(), expectedTotalPaise: z.number().int().positive(),
});

async function priceBasket(basket, session = null) {
  const records = await Medicine.find({
    sku: { $in: basket.map((p) => p.sku) }, expiryDate: { $gt: new Date() },
  }).session(session).lean();
  const bySku = new Map(records.map((r) => [r.sku, r]));
  const lines = basket.map(({ sku, quantity }) => {
    const product = bySku.get(sku);
    if (!product || product.stock < quantity) {
      throw new ApiError(409, 'An item is unavailable in that quantity. Please review your cart.');
    }
    if (product.prescriptionRequired) {
      throw new ApiError(409, 'Prescription items require pharmacist approval before checkout.');
    }
    return {
      medicine: product._id, sku, name: product.name, quantity,
      unitPricePaise: product.discountedPricePaise ?? product.pricePaise,
    };
  });
  const totalPaise = lines.reduce((sum, line) => sum + line.unitPricePaise * line.quantity, 0);
  if (!Number.isSafeInteger(totalPaise)) throw new ApiError(400, 'Invalid order total.');
  return { items: lines, deliveryFeePaise: 0, totalPaise, currency: 'INR' };
}

export async function quote(input, gateway) {
  const priced = await priceBasket(input.items);
  return { ...priced, idempotencyKey: randomUUID(), razorpayAvailable: Boolean(gateway) };
}

function identity(user, input) {
  const { items, addressId, expectedTotalPaise } = input;
  const checkoutKey = createHash('sha256').update(JSON.stringify({ items, addressId, expectedTotalPaise })).digest('hex');
  return {
    checkoutKey, filter: { user, $or: [
      { idempotencyKey: input.idempotencyKey }, { checkoutKey, status: 'pending' },
    ] },
  };
}

async function reserve(user, input) {
  const { checkoutKey, filter } = identity(user, input);
  try {
    return await mongoose.connection.transaction(async (session) => {
      const previous = await Order.findOne(filter).session(session);
      if (previous) return { order: previous, fresh: false };
      const address = await Address.findOne({ _id: input.addressId, user }).session(session);
      if (!address) throw new ApiError(404, 'Delivery address not found.');
      const priced = await priceBasket(input.items, session);
      if (priced.totalPaise !== input.expectedTotalPaise) {
        throw new ApiError(409, 'Prices have changed. Refresh the order summary before paying.');
      }
      for (const line of priced.items) {
        const result = await Medicine.updateOne(
          { _id: line.medicine, stock: { $gte: line.quantity } },
          { $inc: { stock: -line.quantity } }, { session },
        );
        if (!result.modifiedCount) throw new ApiError(409, 'Stock changed. Please review your cart.');
      }
      const order = new Order({
        user, ...priced, address: address._id, shippingAddress: delivery(address),
        idempotencyKey: input.idempotencyKey, checkoutKey,
        reservedUntil: new Date(Date.now() + 15 * 60 * 1000),
      });
      await order.save({ session });
      return { order, fresh: true };
    });
  } catch (err) {
    if (err.code !== 11000) throw err;
    const order = await Order.findOne(filter);
    if (!order) throw err;
    return { order, fresh: false };
  }
}

export async function release(orderId) {
  await mongoose.connection.transaction(async (session) => {
    const order = await Order.findOneAndUpdate(
      { _id: orderId, status: 'pending' }, { $set: { status: 'cancelled' } }, { session },
    );
    if (!order) return;
    for (const item of order.items) {
      await Medicine.updateOne({ _id: item.medicine }, { $inc: { stock: item.quantity } }, { session });
    }
    await Payment.updateOne({ order: orderId, status: { $in: ['pending', 'authorized'] } },
      { $set: { status: 'failed' } }, { session });
  });
}

export function orderView(order, payment, gateway) {
  const canPay = gateway && ['pending', 'failed'].includes(payment?.status)
    && order.status === 'pending' && order.reservedUntil > new Date();
  return {
    id: String(order._id), status: order.status, createdAt: order.createdAt,
    items: order.items, deliveryFeePaise: order.deliveryFeePaise, totalPaise: order.totalPaise,
    shippingAddress: order.shippingAddress, currency: order.currency,
    paymentStatus: payment?.status ?? (order.status === 'cancelled' ? 'failed' : 'pending'),
    ...(canPay && { checkout: {
      key: gateway.keyId, order_id: payment.razorpayOrderId, amount: order.totalPaise, currency: order.currency,
    } }),
  };
}

export async function readOrder(user, id, gateway) {
  const order = await Order.findOne({ _id: id, user });
  if (!order) throw new ApiError(404, 'Order not found.');
  return orderView(order, await Payment.findOne({ order: id }), gateway);
}

export async function history(user, gateway) {
  const orders = await Order.find({ user }).sort({ createdAt: -1 }).limit(50);
  const payments = await Payment.find({ order: { $in: orders.map((o) => o._id) } });
  const byOrder = new Map(payments.map((p) => [String(p.order), p]));
  return orders.map((o) => orderView(o, byOrder.get(o.id), gateway));
}

export async function createOrder(user, input, gateway) {
  const { order, fresh } = await reserve(user, input);
  if (!fresh) {
    if (order.checkoutKey !== identity(user, input).checkoutKey || order.status === 'cancelled') {
      throw new ApiError(409, 'This checkout has changed. Refresh the order summary.');
    }
    if (order.status === 'pending') {
      const address = await Address.findOne({ user, _id: input.addressId });
      if (!address || !isDeepStrictEqual(delivery(address), delivery(order.shippingAddress))) {
        throw new ApiError(409, 'A pending order uses the previous address. Check My orders or wait for the reservation to expire.');
      }
    }
    const payment = await Payment.findOne({ order: order._id });
    if (!payment) throw new ApiError(409, 'Checkout is already starting. Check your orders in a moment.');
    return orderView(order, payment, gateway);
  }
  try {
    // Provider calls must stay outside MongoDB's retryable transaction.
    const remote = await gateway.create(order);
    if (!/^order_[a-zA-Z0-9]+$/.test(remote.id) || remote.amount !== order.totalPaise ||
        remote.currency !== 'INR' || remote.receipt !== order.id || remote.status !== 'created') {
      throw new ApiError(502, 'Razorpay returned an unexpected order.');
    }
    const payment = await Payment.create({
      order: order._id, amountPaise: order.totalPaise, razorpayOrderId: remote.id,
    });
    return orderView(order, payment, gateway);
  } catch (err) {
    await release(order._id);
    throw err;
  }
}
