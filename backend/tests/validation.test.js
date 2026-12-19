import { beforeEach, expect, test } from '@jest/globals';
import { randomBytes } from 'node:crypto';
import { SignJWT, decodeJwt } from 'jose';
import request from 'supertest';
import { createApp } from '../src/app.js';
import { User } from '../src/models/user.js';
import { useTestDatabase } from './helpers/database.js';

useTestDatabase();
const jwtSecret = randomBytes(32).toString('hex');
const valid = { name: 'Test Account', email: 'account@example.test', password: randomBytes(18).toString('hex') };
let api;
beforeEach(() => { api = request(createApp({ jwtSecret })); });

test('persistent mode requires a correctly formatted key', () => {
  for (const key of ['', 'short', '0'.repeat(63), 'z'.repeat(64)]) {
    expect(() => createApp({ jwtSecret: key })).toThrow('JWT_SECRET');
  }
});

test('invalid field types, role assignments and unrecognized properties are rejected', async () => {
  for (const invalid of [
    { role: 'admin' }, { active: true }, { sessionIds: [] }, { passwordHash: 'none' },
    { name: ' ' }, { email: 'no-domain' }, { email: { value: valid.email } }, { phone: '1' },
  ]) {
    const response = await api.post('/api/auth/register').send({ ...valid, ...invalid }).expect(400);
    expect(response.text).not.toContain(valid.password);
  }
  expect(await User.countDocuments()).toBe(0);
});

test('password limits use Unicode characters for the minimum and UTF-8 bytes for the maximum', async () => {
  for (const password of ['a'.repeat(14), ' '.repeat(20), '😺'.repeat(10), 'é'.repeat(37), 'a'.repeat(15) + '\0']) {
    await api.post('/api/auth/register').send({ ...valid, password }).expect(400);
  }
  const exact = 'é'.repeat(36);
  await api.post('/api/auth/register').send({ ...valid, password: exact }).expect(201);
  await api.post('/api/auth/login').send({ email: valid.email, password: exact + 'a' }).expect(400);
  await api.post('/api/auth/login').send({ email: valid.email, password: exact }).expect(200);
});

test('malformed, oversized and non-JSON input return controlled client errors', async () => {
  await api.post('/api/auth/login').type('form').send({ email: valid.email }).expect(415);
  await api.post('/api/auth/login').type('json').send('{"password":').expect(400, { error: 'Invalid JSON.' });
  await api.post('/api/auth/login').send({ name: 'A'.repeat(13000) }).expect(413);
  await api.post('/api/auth/login').send({ email: [valid.email], password: 42 }).expect(400);
});

test('protected routes require a Bearer token, including all admin paths', async () => {
  for (const [verb, path] of [
    ['get', 'auth/me'], ['post', 'auth/logout'], ['post', 'auth/change-password'],
    ['get', 'users/profile'], ['put', 'users/profile'], ['get', 'admin/me'], ['get', 'admin/other'],
  ]) {
    await api[verb]('/api/' + path).expect('WWW-Authenticate', /Bearer/).expect(401);
  }
  await api.get('/api/auth/me').set('Authorization', 'Bearer malformed').expect(401);
  const { body } = await api.post('/api/auth/register').send(valid).expect(201);
  await api.get('/api/auth/me').query({ token: body.token }).expect(401);
  await api.get('/api/auth/me').set('Authorization', 'Basic ' + body.token).expect(401);
});

test('expired, wrong-audience, wrong-issuer and incorrectly signed tokens are rejected', async () => {
  const { body } = await api.post('/api/auth/register').send(valid).expect(201);
  const claims = decodeJwt(body.token);
  const key = Buffer.from(jwtSecret, 'hex');
  for (const [change, secret] of [
    [{ exp: claims.iat - 1 }, key], [{ aud: 'other' }, key], [{ iss: 'other' }, key],
    [{ exp: undefined }, key], [{ jti: undefined }, key], [{ sub: 'invalid' }, key],
    [{}, randomBytes(32)],
  ]) {
    const token = await new SignJWT({ ...claims, ...change })
      .setProtectedHeader({ alg: 'HS256', typ: 'JWT' }).sign(secret);
    await api.get('/api/auth/me').auth(token, { type: 'bearer' }).expect(401);
  }
});

test('a preview signing key is isolated even when a persistent key is supplied', async () => {
  const preview = request(createApp({ preview: true, jwtSecret }));
  const { body } = await preview.post('/api/auth/register').send(valid).expect(201);
  await preview.get('/api/auth/me').auth(body.token, { type: 'bearer' }).expect(200);
  await api.get('/api/auth/me').auth(body.token, { type: 'bearer' }).expect(401);
});

test('auth request limits leave the public catalog available', async () => {
  for (const route of ['/api/auth/login', '/api/auth/register']) {
    for (let i = 0; i < 10; i++) await api.post(route).send({}).expect(400);
    await api.post(route).send({}).expect('Retry-After', /\d+/).expect(429);
  }
  await api.get('/api/catalog').expect(200);
});
