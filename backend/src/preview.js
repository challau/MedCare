import { fileURLToPath } from 'node:url';
import { openPreviewDatabase } from './preview-database.js';
import { start } from './server.js';
import { seedPreview } from './fixtures.js';

const persist = process.env.PREVIEW_PERSIST === 'true';
const storage = persist ? {
  dbPath: fileURLToPath(new URL('../../.local/medcare-db/', import.meta.url)),
  port: 27418,
} : undefined;
const { uri, stopDb } = await openPreviewDatabase(storage);
try {
  await start({ uri, preview: true, initialize: seedPreview, stopDb });
  console.log(persist ? 'Local accounts and orders persist across restarts.' : 'Temporary preview. Data clears on exit.');
} catch (err) {
  await stopDb();
  throw err;
}
