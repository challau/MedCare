import { test, expect } from '@jest/globals';
import { randomBytes } from 'node:crypto';
import mongoose from 'mongoose';
import request from 'supertest';
import { createApp } from '../src/app.js';
import { products, seedPreview } from '../src/fixtures.js';
import { Category, Medicine } from '../src/models/index.js';
import { useTestDatabase } from './helpers/database.js';

useTestDatabase();
const api = request(createApp({ jwtSecret: randomBytes(32).toString('hex') }));

test('health shows database readiness without credentials', async () => {
  await api.get('/api/health').expect(200, { status: 'ready' });
});
test('catalog is unseeded by default and read only', async () => {
  await api.get('/api/catalog').expect(200, { preview: false, products: [] });
  await api.post('/api/catalog').send({}).expect(404);
});
test('the new medicine and category records preserve the Flutter catalog contract', async () => {
  await seedPreview();
  expect(await Medicine.countDocuments()).toBe(9);
  expect(await Category.countDocuments()).toBe(8);
  await request(createApp({ preview: true })).get('/api/catalog').expect(200, { preview: true, products });
});
test('the legacy catalog is read only and never masks expired medicine records', async () => {
  const old = mongoose.connection.collection('previewproducts');
  await old.insertOne({ ...products[0], internal: 'private' });
  await api.get('/api/catalog').expect(200, { preview: false, products: [products[0]] });
  await seedPreview();
  await Medicine.updateMany({}, { expiryDate: new Date(0) });
  await api.get('/api/catalog').expect(200, { preview: false, products: [] });
  expect(await old.countDocuments()).toBe(1);
});
