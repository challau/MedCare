import { browserClient } from './auth/web.js';
import { checkoutRoutes } from './checkout/routes.js';
import { razorpay } from './checkout/razorpay.js';
import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import { rateLimit } from 'express-rate-limit';
import { fileURLToPath } from 'node:url';
import mongoose from 'mongoose';
import { accountRoutes } from './auth/routes.js';
import { createTokenService } from './auth/tokens.js';
import { handleError } from './middleware/errors.js';
import { readCatalog } from './catalog.js';

export function createApp({ preview = false, jwtSecret = process.env.JWT_SECRET, gateway = razorpay() } = {}) {
  const tokens = createTokenService({ preview, jwtSecret });
  const app = express();
  app.disable('x-powered-by');
  const paymentOrigins = gateway ? ['https://*.razorpay.com'] : [];
  app.use(helmet({
    crossOriginOpenerPolicy: { policy: 'same-origin-allow-popups' },
    contentSecurityPolicy: { directives: {
      scriptSrc: ["'self'", "'wasm-unsafe-eval'", ...(gateway ? ['https://checkout.razorpay.com'] : [])],
      frameSrc: ["'self'", ...paymentOrigins],
      connectSrc: ["'self'", ...paymentOrigins],
      formAction: ["'self'", ...paymentOrigins],
      workerSrc: ["'self'", 'blob:'],
      imgSrc: ["'self'", 'blob:', 'data:', ...paymentOrigins],
    } },
    // Plain HTTP loopback is supported for the local preview.
    ...(preview && { strictTransportSecurity: false }),
  }));
  app.use('/api', cors({ credentials: true, origin: process.env.WEB_ORIGIN || 'http://localhost:8080' }),
    rateLimit({ windowMs: 60000, limit: 120, standardHeaders: true, legacyHeaders: false,
      message: { error: 'Too many requests. Try again in one minute.' } }));
  app.use('/api', browserClient, accountRoutes(tokens), checkoutRoutes(tokens, gateway));
  app.get('/api/health', (_req, res) => {
    const ready = mongoose.connection.readyState === 1;
    res.status(ready ? 200 : 503).json({ status: ready ? 'ready' : 'unavailable' });
  });
  app.get('/api/catalog', async (_req, res) => {
    const products = await readCatalog();
    res.json({ preview, products });
  });
  app.use('/api', (_req, res) => res.status(404).json({ error: 'Route not found' }));
  app.use(express.static(fileURLToPath(new URL('../../flutter_app/build/web', import.meta.url))));
  app.use(handleError);
  return app;
}
