import { expect, test } from '@jest/globals';
import { randomUUID } from 'node:crypto';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import mongoose from 'mongoose';
import request from 'supertest';
import { createApp } from '../src/app.js';
import { seedPreview } from '../src/fixtures.js';
import { initializeModels, Medicine } from '../src/models/index.js';
import { openPreviewDatabase } from '../src/preview-database.js';

test('a saved preview accepts the original credentials after a full database restart', async () => {
  const dbPath = await mkdtemp(join(tmpdir(), 'medcare-login-'));
  const credentials = { email: 'restart@example.test', password: randomUUID() };
  const browser = { 'X-MedCare-Client': 'web' };
  let db;
  async function boot(port) {
    db = await openPreviewDatabase({ dbPath, port });
    await mongoose.connect(db.uri);
    await initializeModels();
    await seedPreview();
    return request.agent(createApp({ preview: true, gateway: null }));
  }
  async function stop() {
    await mongoose.disconnect();
    await db?.stopDb();
    db = undefined;
  }
  try {
    const first = await boot();
    const port = db.port;
    const registration = await first.post('/api/auth/register').set(browser)
      .send({ ...credentials, name: 'Demo User' }).expect(201);
    await first.post('/api/auth/logout').set(browser).expect(204);
    await Medicine.updateOne({ sku: 'MC-103' }, { $set: { stock: 7 } });
    await stop();
    const restarted = await boot(port);
    await restarted.post('/api/auth/login').set(browser)
      .send({ ...credentials, password: randomUUID() }).expect(401);
    await restarted.post('/api/auth/login').set(browser).send(credentials).expect(200);
    await restarted.get('/api/auth/session').set(browser).expect(200, { user: registration.body.user });
    expect(await Medicine.countDocuments({ sku: 'MC-103' })).toBe(1);
    expect((await Medicine.findOne({ sku: 'MC-103' })).stock).toBe(7);
  } finally {
    await stop();
    await rm(dbPath, { recursive: true, force: true });
  }
}, 120000);
