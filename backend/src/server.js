import { razorpay } from './checkout/razorpay.js';
import { expireReservations } from './checkout/payments.js';
import { pathToFileURL } from 'node:url';
import mongoose from 'mongoose';
import { createApp } from './app.js';
import { initializeModels } from './models/index.js';

export async function start({ uri, preview = false, initialize, stopDb } = {}) {
  if (!uri) throw new Error('Set MONGODB_URI in backend/.env or use npm run preview');
  const gateway = razorpay();
  const app = createApp({ preview, gateway });
  const port = Number(process.env.PORT || 4180);
  const host = preview ? '127.0.0.1' : process.env.HOST || '127.0.0.1';
  let server;
  try {
    await mongoose.connect(uri, { serverSelectionTimeoutMS: 6000 });
    await initializeModels();
    await initialize?.();
    await new Promise((resolve, reject) => {
      server = app.listen(port, host, (error) => error ? reject(error) : resolve());
    });
  } catch (err) {
    await mongoose.disconnect();
    throw err;
  }
  console.log('MedCare at http://' + host + ':' + server.address().port);
  let sweeping = false;
  const timer = gateway && setInterval(async () => {
    if (sweeping) return;
    sweeping = true;
    try { await expireReservations(gateway); }
    catch (err) { console.error('Could not check reservations:', err.name); }
    finally { sweeping = false; }
  }, 60000).unref();
  async function shutdown() {
    clearInterval(timer);
    await new Promise((resolve) => server.close(resolve));
    await mongoose.disconnect();
    await stopDb?.();
  }
  process.once('SIGINT', shutdown);
  process.once('SIGTERM', shutdown);
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  start({ uri: process.env.MONGODB_URI }).catch(err => {
    const configuration = err.message.startsWith('Set JWT_SECRET') || err.message.startsWith('Set MONGODB_URI');
    console.error(configuration ? err.message : 'MedCare startup failed: ' + (err.code || err.name));
    process.exitCode = 1;
  });
}
