import { beforeEach, expect, test } from '@jest/globals';
import { createHmac, randomBytes, randomUUID } from 'node:crypto';
import request from 'supertest';
import { createApp } from '../src/app.js';
import { seedPreview } from '../src/fixtures.js';
import { Medicine, Order, Payment } from '../src/models/index.js';
import { razorpay } from '../src/checkout/razorpay.js';
import { expireReservations } from '../src/checkout/payments.js';
import { useTestDatabase } from './helpers/database.js';

useTestDatabase({ transactions: true });
const secret = randomBytes(24).toString('hex');
const webhook = randomBytes(24).toString('hex');
const settings = { RAZORPAY_KEY_ID: 'rzp_test_fixture', RAZORPAY_KEY_SECRET: secret, RAZORPAY_WEBHOOK_SECRET: webhook };
const jwtSecret = randomBytes(32).toString('hex');
const signup = () => ({ name: 'Example Customer', email: randomUUID() + '@example.test', password: randomUUID() });
const address = {
  recipient: 'Example Customer', phone: '9876543210', line1: '12 Example Road', line2: 'Unit 7',
  city: 'Bengaluru', state: 'Karnataka', postalCode: '560001',
};
const browser = { 'X-MedCare-Client': 'web' };
const items = [{ sku: 'MC-103', quantity: 2 }];
const sign = (key, data) => createHmac('sha256', key).update(data).digest('hex');
let api, gateway, auth, payload, remote, created, offline;

async function customer() {
  const { body } = await api.post('/api/auth/register').send(signup()).expect(201);
  return { Authorization: 'Bearer ' + body.token };
}

beforeEach(async () => {
  await seedPreview();
  created = 0;
  offline = false;
  remote = { id: 'pay_Example', order_id: 'order_1', amount: 49800, currency: 'INR', status: 'captured', captured: true };
  gateway = razorpay(settings, async (url, options) => {
    if (offline) throw new Error('offline');
    let response;
    if (url.endsWith('/orders')) {
      response = { ...JSON.parse(options.body), status: 'created', id: 'order_' + (++created) };
    } else if (url.endsWith('/payments')) response = { items: [remote] };
    else response = remote;
    return { ok: true, json: async () => response };
  });
  api = request(createApp({ jwtSecret, gateway }));
  auth = await customer();
  const { body } = await api.post('/api/addresses').set(auth).send(address).expect(201);
  payload = { items, addressId: body.address.id, idempotencyKey: randomUUID(), expectedTotalPaise: 49800 };
});

const place = (input = payload, headers = auth) => api.post('/api/payments/create-order').set(headers).send(input);
const stock = async () => (await Medicine.findOne({ sku: 'MC-103' })).stock;
const proof = () => ({
  razorpay_order_id: remote.order_id, razorpay_payment_id: remote.id,
  razorpay_signature: sign(secret, remote.order_id + '|' + remote.id),
});
const verify = (data = proof(), headers = auth) => api.post('/api/payments/verify').set(headers).send(data);
function notify(type, data, key = webhook) {
  const raw = JSON.stringify({ event: type, payload: { payment: { entity: data } } }, null, 2);
  return api.post('/api/payments/webhook').type('json')
    .set('X-Razorpay-Signature', sign(key, raw)).send(raw);
}

test('browser uses an HttpOnly session, checks the origin, restores identity, then clears it', async () => {
  const agent = request.agent(createApp({ jwtSecret, gateway }));
  const account = signup();
  const session = await agent.post('/api/auth/register').set(browser).send(account).expect(201);
  expect(session.headers['set-cookie'][0]).toMatch(/HttpOnly; SameSite=Strict/);
  expect(session.body.token).toBeUndefined();
  await agent.get('/api/auth/session').set(browser).expect(200, { user: session.body.user });
  await agent.get('/api/auth/me').expect(401);
  await agent.post('/api/auth/logout').set(browser).set('Origin', 'https://other.test').expect(403);
  await agent.post('/api/auth/logout').set(browser).expect(204);
  await agent.get('/api/auth/session').set(browser).expect(200, { user: null });
  await agent.post('/api/auth/login').set(browser).send({ email: account.email, password: account.password }).expect(200);
  await agent.get('/api/addresses').set(browser).expect(200, { addresses: [] });
});

test('addresses validate Indian phone and PIN formats, scope every mutation and support removal', async () => {
  const url = '/api/addresses/' + payload.addressId;
  await api.get('/api/addresses').expect(401);
  for (const invalid of [{ postalCode: '123' }, { phone: '2345' }, { user: 'other' }]) {
    await api.post('/api/addresses').set(auth).send({ ...address, ...invalid }).expect(400);
  }
  const other = await customer();
  await api.get('/api/addresses').set(other).expect(200, { addresses: [] });
  await api.put(url).set(other).send(address).expect(404);
  await api.delete(url).set(other).expect(404);
  await place(payload, other).expect(404);
  const changed = await api.put(url).set(auth).send({ ...address, city: 'Mysuru', line2: undefined }).expect(200);
  expect(changed.body.address.phone).toEqual('+919876543210');
  expect(changed.body.address.city).toBe('Mysuru');
  expect(changed.body.address.line2).toBeUndefined();
  await api.delete(url).set(auth).expect(204);
  await api.get('/api/addresses').set(auth).expect(200, { addresses: [] });
});

test('without test keys checkout can quote but never creates or charges an order', async () => {
  expect(razorpay({ ...settings, RAZORPAY_KEY_ID: 'rzp_live_unused' })).toBeNull();
  api = request(createApp({ jwtSecret, gateway: null }));
  const result = await api.post('/api/checkout/quote').set(auth).send({ items }).expect(200);
  expect(result.body).toMatchObject({ totalPaise: 49800, razorpayAvailable: false, currency: 'INR' });
  await place().expect(503);
  expect(await stock()).toBe(10);
  expect(await Order.countDocuments()).toBe(0);
});

test('editing the selected address cannot silently reuse an old delivery snapshot', async () => {
  const { body } = await place().expect(201);
  await api.put('/api/addresses/' + payload.addressId).set(auth)
    .send({ ...address, line1: '24 New Road' }).expect(200);
  await place({ ...payload, idempotencyKey: randomUUID() }).expect(409);
  const saved = await api.get('/api/orders/' + body.id).set(auth).expect(200);
  expect(saved.body.shippingAddress.line1).toBe(address.line1);
  expect(created).toBe(1);
  expect(await stock()).toBe(8);
});

test('rejects changed totals, client prices, duplicate lines, insufficient stock, expired and prescription items', async () => {
  await place({ ...payload, expectedTotalPaise: 1 }).expect(409);
  await place({ ...payload, price: 1 }).expect(400);
  await place({ ...payload, items: [...items, ...items] }).expect(400);
  await place({ ...payload, items: [{ sku: 'MC-103', quantity: 11 }] }).expect(409);
  await Medicine.updateOne({ sku: 'MC-103' }, { prescriptionRequired: true });
  await place().expect(409);
  await Medicine.updateOne({ sku: 'MC-103' }, { prescriptionRequired: false, expiryDate: new Date(0) });
  await place().expect(409);
  expect(await stock()).toBe(10);
  expect(created).toBe(0);
});

test('reserves exactly once, isolates orders by customer and verifies capture before confirming', async () => {
  const { body } = await place().expect(201);
  expect(body.checkout).toEqual({ key: settings.RAZORPAY_KEY_ID, amount: 49800, order_id: 'order_1', currency: 'INR' });
  expect((await place().expect(201)).body.id).toBe(body.id);
  expect((await place({ ...payload, idempotencyKey: randomUUID() }).expect(201)).body.id).toBe(body.id);
  expect(created).toBe(1);
  expect(await stock()).toBe(8);
  const other = await customer();
  await verify(proof(), other).expect(404);
  await api.get('/api/orders/' + body.id).set(other).expect(404);
  await api.get('/api/orders/my-orders').set(other).expect(200, { orders: [] });
  await verify({ ...proof(), razorpay_signature: '0'.repeat(64) }).expect(400);
  remote.amount = 49000;
  await verify().expect(409);
  remote = { ...remote, amount: 49800, status: 'authorized', captured: false };
  const authorized = (await verify().expect(200)).body;
  expect(authorized).toMatchObject({ status: 'pending', paymentStatus: 'authorized' });
  expect(authorized.checkout).toBeUndefined();
  await notify('payment.failed', { ...remote, id: 'pay_OlderAttempt', status: 'failed' }).expect(200);
  expect((await place().expect(201)).body.checkout).toBeUndefined();
  remote = { ...remote, status: 'captured', captured: true };
  for (let i = 0; i < 2; i++) {
    expect((await verify().expect(200)).body).toMatchObject({ paymentStatus: 'paid', status: 'confirmed' });
  }
  await notify('payment.failed', { ...remote, status: 'failed' }).expect(200);
  expect((await Payment.findOne()).status).toBe('paid');
  expect(await stock()).toBe(8);
});

test('raw webhook validation, duplicate delivery and a successful retry after failure', async () => {
  await place().expect(201);
  await notify('payment.captured', remote, secret).expect(400);
  await notify('payment.failed', { ...remote, id: 'pay_First', status: 'failed', captured: false }).expect(200);
  expect((await Payment.findOne()).status).toBe('failed');
  await notify('payment.captured', remote).expect(200);
  await notify('order.paid', remote).expect(200);
  expect((await Order.findOne()).status).toBe('confirmed');
  expect(await stock()).toBe(8);
});

test('provider failure releases stock, and abandoned reservations release once even if a capture arrives late', async () => {
  offline = true;
  await place().expect(502);
  expect(await stock()).toBe(10);
  offline = false;
  const { body } = await place({ ...payload, idempotencyKey: randomUUID() }).expect(201);
  await Order.updateOne({ _id: body.id }, { reservedUntil: new Date(0) });
  remote = { ...remote, status: 'failed', captured: false };
  await expireReservations(gateway);
  await expireReservations(gateway);
  expect(await stock()).toBe(10);
  await notify('payment.captured', { ...remote, status: 'captured', captured: true }).expect(200);
  expect((await Order.findById(body.id)).status).toBe('payment_review');
  expect(await stock()).toBe(10);
});

test('a late browser status check retrieves a captured payment even without a webhook', async () => {
  const { body } = await place().expect(201);
  const response = await api.post('/api/payments/status').set(auth).send({ orderId: body.id }).expect(200);
  expect(response.body).toMatchObject({ status: 'confirmed', paymentStatus: 'paid' });
});

test('concurrent checkouts for the last stock cannot both reserve it', async () => {
  await Medicine.updateOne({ sku: 'MC-103' }, { stock: 2 });
  const second = await customer();
  const { body } = await api.post('/api/addresses').set(second).send(address).expect(201);
  const responses = await Promise.all([place(), place({ ...payload, addressId: body.address.id }, second)]);
  expect(responses.map((r) => r.status).sort()).toEqual([201, 409]);
  expect(await stock()).toBe(0);
});
