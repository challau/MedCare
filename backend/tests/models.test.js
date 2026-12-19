import { test, expect } from '@jest/globals';
import { Types } from 'mongoose';
import { Address, Cart, Category, Medicine, Order, Payment, User } from '../src/models/index.js';
import { seedPreview } from '../src/fixtures.js';
import { useTestDatabase } from './helpers/database.js';

useTestDatabase();
const user = new Types.ObjectId();
const medicine = new Types.ObjectId();
const delivery = {
  recipient: 'Sample Customer', phone: '+919000000000', line1: 'Example Road',
  city: 'Bengaluru', state: 'Karnataka', postalCode: '560001',
};
const order = {
  user, address: new Types.ObjectId(), shippingAddress: delivery, idempotencyKey: 'sample-order',
  items: [{ medicine, sku: 'MC-101', name: 'Sample', unitPricePaise: 1200, quantity: 2 }],
  deliveryFeePaise: 100, totalPaise: 2500,
};
const duplicate = { code: 11000 };

test('user schema rejects plain text, unknown roles and invalid email addresses', async () => {
  const record = new User({ name: 'Test', email: 'x', passwordHash: 'plain', role: 'owner' });
  await expect(record.validate()).rejects.toMatchObject({
    errors: { email: expect.anything(), passwordHash: expect.anything(), role: expect.anything() },
  });
});

test('category slugs and case-insensitive category names are unique', async () => {
  await Category.create({ name: 'Baby Care', slug: 'baby-care' });
  await expect(Category.create({ name: 'BABY CARE', slug: 'baby' })).rejects.toMatchObject(duplicate);
  await expect(Category.create({ name: 'Care', slug: 'baby-care' })).rejects.toMatchObject(duplicate);
});

test('medicine references a category, validates prices, images and inventory, and has a unique SKU', async () => {
  await seedPreview();
  const item = await Medicine.findOne({ sku: 'MC-101' }).populate('category');
  expect(item.category.name).toBe('Personal Care');
  const { _id, ...copy } = item.toObject({ depopulate: true });
  await expect(Medicine.create(copy)).rejects.toMatchObject(duplicate);
  for (const invalid of [
    { pricePaise: -100 }, { pricePaise: 2400.5 }, { discountedPricePaise: copy.pricePaise + 100 },
    { stock: -1 }, { stock: 2.25 }, { category: null }, { expiryDate: null },
    { assetIndex: undefined }, { imageUrl: 'file:///none' }, { assetIndex: 9 },
  ]) {
    await expect(new Medicine({ ...copy, ...invalid }).validate()).rejects.toMatchObject({ name: 'ValidationError' });
  }
  await new Medicine({ ...copy, assetIndex: undefined, imageUrl: 'https://example.test/one.jpg' }).validate();
});

test('only one cart per customer with positive quantities and distinct medicines', async () => {
  const item = { medicine, quantity: 1 };
  const cart = await Cart.create({ user, items: [item] });
  expect(cart.items[0]._id).toBeDefined();
  await expect(Cart.create({ user })).rejects.toMatchObject(duplicate);
  for (const items of [[null], [item, item], [{ medicine, quantity: 0 }], [{ medicine, quantity: 1.5 }]]) {
    await expect(new Cart({ user, items }).validate()).rejects.toMatchObject({ name: 'ValidationError' });
  }
});

test('only one default address per user, other addresses can coexist', async () => {
  await Address.create({ ...delivery, user, isDefault: true });
  await Address.create({ ...delivery, user });
  await Address.create({ ...delivery, user: new Types.ObjectId(), isDefault: true });
  await expect(Address.create({ ...delivery, user, isDefault: true })).rejects.toMatchObject(duplicate);
  await expect(new Address({ ...delivery, user, postalCode: '000' }).validate()).rejects.toThrow();
});

test('orders keep delivery and price snapshots and reject inconsistent totals and duplicate submissions', async () => {
  const record = await Order.create(order);
  expect(record.status).toBe('pending');
  expect(record.shippingAddress.city).toBe(delivery.city);
  await expect(Order.create(order)).rejects.toMatchObject(duplicate);
  for (const invalid of [{ items: [] }, { totalPaise: 2400 }, { status: 'other' }, { shippingAddress: null }]) {
    await expect(new Order({ ...order, ...invalid }).validate()).rejects.toMatchObject({ name: 'ValidationError' });
  }
});

test('payments require valid amounts, unique provider identifiers and at most one paid record per order', async () => {
  const payment = { order: new Types.ObjectId(), amountPaise: 2500, razorpayOrderId: 'order_one' };
  const first = await Payment.create(payment);
  expect(first.status).toBe('pending');
  await expect(Payment.create(payment)).rejects.toMatchObject(duplicate);
  await expect(new Payment({ ...payment, amountPaise: 0 }).validate()).rejects.toThrow();
  await expect(new Payment({ ...payment, status: 'paid' }).validate()).rejects.toThrow();
  first.status = 'paid';
  first.razorpayPaymentId = 'pay_one';
  await first.save();
  const second = { ...payment, razorpayOrderId: 'order_two', status: 'paid', razorpayPaymentId: 'pay_two' };
  await expect(Payment.create(second)).rejects.toMatchObject(duplicate);
  await expect(Payment.create({ ...second, order: new Types.ObjectId(), razorpayPaymentId: 'pay_one' }))
    .rejects.toMatchObject(duplicate);
});
