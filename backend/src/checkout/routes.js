import express from 'express';
import { rateLimit } from 'express-rate-limit';
import { z } from 'zod';
import { requireAuth } from '../middleware/auth.js';
import { ApiError } from '../middleware/errors.js';
import { Order } from '../models/order.js';
import { addresses, objectId } from './addresses.js';
import { basketInput, checkoutInput, createOrder, history, quote, readOrder } from './orders.js';
import { receiveWebhook, reconcile, verifyCheckout } from './payments.js';

export function checkoutRoutes(tokens, gateway) {
  const router = express.Router();
  const paths = ['/addresses', '/checkout', '/orders', '/payments'];
  const requirePayment = (_req, _res, next) => {
    if (!gateway) throw new ApiError(503, 'Razorpay test keys are not configured.');
    next();
  };
  router.use(paths, (_req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
  });
  router.post('/payments/webhook', requirePayment,
    express.raw({ type: 'application/json', limit: '256kb', inflate: false }),
    async (req, res) => {
      await receiveWebhook(req.body, req.get('X-Razorpay-Signature'), gateway);
      res.json({ received: true });
    });

  router.use(paths, requireAuth(tokens), express.json({ limit: '24kb', inflate: false }));
  router.use('/addresses', addresses);
  router.post('/checkout/quote', async (req, res) => {
    res.json(await quote(basketInput.parse(req.body), gateway));
  });
  router.get('/orders/my-orders', async (req, res) => {
    res.json({ orders: await history(req.auth.userId, gateway) });
  });
  router.get('/orders/:id', async (req, res) => {
    res.json(await readOrder(req.auth.userId, objectId.parse(req.params.id), gateway));
  });

  router.use('/payments', requirePayment, rateLimit({
    limit: 30, windowMs: 60000, keyGenerator: (req) => req.auth.userId,
    message: { error: 'Please wait a minute before trying again.' },
  }));
  router.post('/payments/create-order', async (req, res) => {
    res.status(201).json(await createOrder(req.auth.userId, checkoutInput.parse(req.body), gateway));
  });
  router.post('/payments/verify', async (req, res) => {
    res.json(await verifyCheckout(req.auth.userId, req.body, gateway));
  });
  router.post('/payments/status', async (req, res) => {
    const { orderId } = z.strictObject({ orderId: objectId }).parse(req.body);
    const order = await Order.findOne({ _id: orderId, user: req.auth.userId });
    if (!order) throw new ApiError(404, 'Order not found.');
    await reconcile(order, gateway);
    res.json(await readOrder(req.auth.userId, orderId, gateway));
  });
  return router;
}
