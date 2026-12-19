import { mkdir } from 'node:fs/promises';
import { MongoMemoryReplSet } from 'mongodb-memory-server-core';

// A saved replica set records its own host and port in its MongoDB configuration.
export async function openPreviewDatabase({ dbPath, port } = {}) {
  if (dbPath) await mkdir(dbPath, { recursive: true, mode: 0o700 });
  const db = await MongoMemoryReplSet.create({
    instanceOpts: dbPath ? [{ dbPath, port }] : [],
    replSet: { count: 1, ip: '127.0.0.1', storageEngine: 'wiredTiger' },
    binary: { version: '8.2.6' },
  });
  const stopDb = () => db.stop({ doCleanup: !dbPath, force: false });
  const uri = db.getUri('preview');
  const boundPort = Number(new URL(uri).port);
  if (port && boundPort !== port) {
    await stopDb();
    throw new Error('MedCare database port is busy. Stop the other preview and retry.');
  }
  return { uri, stopDb, port: boundPort };
}
