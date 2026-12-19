import { createHmac, timingSafeEqual } from 'node:crypto';
import { ApiError } from '../middleware/errors.js';

function validSignature(secret, message, signature) {
  if (!secret || !/^[0-9a-f]{64}$/i.test(signature ?? '')) return false;
  const expected = createHmac('sha256', secret).update(message).digest();
  return timingSafeEqual(expected, Buffer.from(signature, 'hex'));
}

// Only Razorpay test accounts are permitted in this build.
export function razorpay(env = process.env, transport = fetch) {
  const keyId = env.RAZORPAY_KEY_ID?.trim();
  const secret = env.RAZORPAY_KEY_SECRET?.trim();
  const webhookSecret = env.RAZORPAY_WEBHOOK_SECRET?.trim();
  if (!/^rzp_test_[a-zA-Z0-9]+$/.test(keyId ?? '') || !secret) return null;

  async function request(path, data) {
    try {
      const response = await transport('https://api.razorpay.com/v1/' + path, {
        method: data ? 'POST' : 'GET', redirect: 'error', signal: AbortSignal.timeout(10000),
        headers: {
          Authorization: 'Basic ' + Buffer.from(keyId + ':' + secret).toString('base64'),
          'Content-Type': 'application/json',
        },
        body: data ? JSON.stringify(data) : undefined,
      });
      if (!response.ok) throw new Error('Razorpay request failed.');
      return await response.json();
    } catch {
      throw new ApiError(502, 'Razorpay could not complete the request. Please try again.');
    }
  }

  return {
    keyId,
    create: (order) => request('orders', {
      amount: order.totalPaise, currency: 'INR', receipt: order.id,
    }),
    fetchPayment: (id) => request('payments/' + encodeURIComponent(id)),
    listPayments: (id) => request('orders/' + encodeURIComponent(id) + '/payments'),
    verifyCheckout: (orderId, paymentId, signature) => validSignature(secret, orderId + '|' + paymentId, signature),
    verifyWebhook: (raw, signature) => validSignature(webhookSecret, raw, signature),
  };
}
