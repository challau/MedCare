import { beforeAll, afterAll, afterEach } from '@jest/globals';
import mongoose from 'mongoose';
import { MongoMemoryServer, MongoMemoryReplSet } from 'mongodb-memory-server-core';
import { initializeModels } from '../../src/models/index.js';

// Never accept an external database URI in the test suite.
export function useTestDatabase({ transactions = false } = {}) {
  let db;
  beforeAll(async () => {
    const binary = { version: '8.2.6' };
    db = transactions ? await MongoMemoryReplSet.create({ replSet: { count: 1 }, binary })
      : await MongoMemoryServer.create({ binary });
    await mongoose.connect(db.getUri('medcare_test'));
    await initializeModels();
  }, 120000);

  afterEach(async () => {
    if (mongoose.connection.readyState !== 1) return;
    await Promise.all(Object.values(mongoose.connection.collections).map((c) => c.deleteMany({})));
  });
  afterAll(async () => {
    await mongoose.disconnect();
    await db?.stop();
  });
}
