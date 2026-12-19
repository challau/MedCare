import { beforeEach, expect, test } from '@jest/globals';
import { randomBytes } from 'node:crypto';
import bcrypt from 'bcrypt';
import request from 'supertest';
import { decodeJwt } from 'jose';
import { createApp } from '../src/app.js';
import { User, maxSessions } from '../src/models/user.js';
import { newAccount } from '../src/auth/accounts.js';
import { useTestDatabase } from './helpers/database.js';

useTestDatabase();
let api;
beforeEach(() => {
  api = request(createApp({ jwtSecret: randomBytes(32).toString('hex') }));
});

const email = 'customer@example.test';
const password = randomBytes(20).toString('hex');
const credentials = { email, password };
const valid = { name: 'Sample Customer', ...credentials };
const bearer = (token) => ({ Authorization: 'Bearer ' + token });

async function register(input = valid) {
  const { body } = await api.post('/api/auth/register').send(input).expect(201);
  return body;
}

test('register normalizes identity, hashes the full password, and returns only public fields', async () => {
  const { user, token, expiresIn } = await register({ ...valid, email: ' Customer@Example.Test ', name: '  Sample Customer ' });
  expect(user).toEqual({
    id: expect.any(String), name: valid.name, email, role: 'customer', phone: null, createdAt: expect.any(String),
  });
  expect(expiresIn).toBe(3600);
  const record = await User.findById(user.id).select('+passwordHash +sessionIds');
  expect(await bcrypt.compare(password, record.passwordHash)).toBe(true);
  expect(bcrypt.getRounds(record.passwordHash)).toBe(12);
  expect(record.sessionIds).toEqual([decodeJwt(token).jti]);
  expect(decodeJwt(token).sub).toBe(user.id);
  expect(JSON.stringify(record)).not.toContain('passwordHash');
  expect(JSON.stringify(record)).not.toContain('sessionIds');
  const projected = await User.findById(user.id).lean();
  for (const key of ['password', 'passwordHash', 'sessionIds']) expect(projected).not.toHaveProperty(key);
  for (const route of ['/api/auth/me', '/api/users/profile']) {
    await api.get(route).set(bearer(token)).expect('Cache-Control', 'no-store').expect(200, { user });
  }
});

test('simultaneous registrations with case variants create one account', async () => {
  const replies = await Promise.all([email, email.toUpperCase()].map((address) =>
    api.post('/api/auth/register').send({ ...valid, email: address })));
  expect(replies.map((r) => r.status).sort()).toEqual([201, 409]);
  expect(await User.countDocuments()).toBe(1);
});

test('unknown, inactive and wrong-password logins have the same generic response', async () => {
  const denied = { error: 'Invalid email or password.' };
  await api.post('/api/auth/login').send(credentials).expect(401, denied);
  const { token } = await register();
  await api.post('/api/auth/login').send({ email, password: 'wrong password' }).expect(401, denied);
  await User.updateOne({ email }, { active: false });
  await api.post('/api/auth/login').send(credentials).expect(401, denied);
  await api.get('/api/auth/me').set(bearer(token)).expect(401);
});

test('logout invalidates only the current session and a revoked token cannot be reused', async () => {
  const session = await register();
  const { body: second } = await api.post('/api/auth/login').send(credentials).expect(200);
  expect(second.user).toEqual(session.user);
  expect(second.token).not.toBe(session.token);
  await api.post('/api/auth/logout').set(bearer(session.token)).expect(204);
  await api.get('/api/auth/me').set(bearer(session.token)).expect(401);
  await api.post('/api/auth/logout').set(bearer(session.token)).expect(401);
  await api.get('/api/auth/me').set(bearer(second.token)).expect(200, { user: session.user });
});

test('the session limit retires the oldest token', async () => {
  const first = await register();
  let latest;
  for (let i = 0; i < maxSessions; i++) {
    const { body } = await api.post('/api/auth/login').send(credentials).expect(200);
    latest = body.token;
  }
  await api.get('/api/auth/me').set(bearer(first.token)).expect(401);
  await api.get('/api/auth/me').set(bearer(latest)).expect(200);
  expect((await User.findOne({ email }).select('+sessionIds')).sessionIds).toHaveLength(maxSessions);
});

test('only the signed-in profile can change and protected fields are rejected', async () => {
  const first = await register();
  const other = await register({ ...valid, email: 'other@example.test' });
  for (const change of [{}, { phone: 'abc' }, { name: '  ' }, { role: 'admin' }, { email: other.user.email },
    { id: other.user.id }, { passwordHash: 'none' }, { $set: { role: 'admin' } }]) {
    await api.put('/api/users/profile').set(bearer(first.token)).send(change).expect(400);
  }
  const profile = { ...first.user, name: 'New Name', phone: '+919000000000' };
  await api.put('/api/users/profile').set(bearer(first.token))
    .send({ name: '  New Name ', phone: profile.phone }).expect(200, { user: profile });
  await api.get('/api/auth/me').set(bearer(first.token)).expect(200, { user: profile });
  await api.get('/api/users/profile').set(bearer(other.token)).expect(200, { user: other.user });
  await api.put('/api/users/profile').set(bearer(first.token)).send({ phone: null })
    .expect(200, { user: { ...profile, phone: null } });
});

test('password change requires the old password, revokes all sessions, and accepts only the new login', async () => {
  const first = await register();
  const { body: second } = await api.post('/api/auth/login').send(credentials).expect(200);
  const change = (input) => api.post('/api/auth/change-password').set(bearer(first.token)).send(input);
  const newPassword = randomBytes(20).toString('hex');
  await change({ currentPassword: password, newPassword: password }).expect(400);
  await change({ currentPassword: password, newPassword: 'short' }).expect(400);
  await change({ currentPassword: 'wrong', newPassword }).expect(403);
  await change({ currentPassword: password, newPassword }).expect(204);
  for (const token of [first.token, second.token]) await api.get('/api/auth/me').set(bearer(token)).expect(401);
  await api.post('/api/auth/login').send(credentials).expect(401);
  await api.post('/api/auth/login').send({ email, password: newPassword }).expect(200);
});

test('admin access depends on the current stored role and never on client-supplied fields', async () => {
  await api.get('/api/admin/me').expect(401);
  const customer = await register();
  await api.get('/api/admin/me?role=admin').set(bearer(customer.token)).expect(403);
  const adminInput = { ...credentials, email: 'admin@example.test' };
  const admin = await newAccount({ ...valid, ...adminInput }, 'admin');
  await admin.save();
  const { body } = await api.post('/api/auth/login').send(adminInput).expect(200);
  await api.get('/api/admin/me').set(bearer(body.token)).expect(200, { user: body.user });
  await User.updateOne({ _id: admin._id }, { role: 'customer' });
  await api.get('/api/admin/me').set(bearer(body.token)).expect(403);
});
