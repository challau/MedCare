import { sendSession, clearSession } from './web.js';
import express from 'express';
import { rateLimit } from 'express-rate-limit';
import { ApiError } from '../middleware/errors.js';
import { requireAuth, requireRole } from '../middleware/auth.js';
import * as accounts from './accounts.js';
import * as schema from './validation.js';

function throttle(limit, skipSuccessfulRequests = false) {
  return rateLimit({
    windowMs: 15 * 60 * 1000, limit, skipSuccessfulRequests,
    standardHeaders: 'draft-8', legacyHeaders: false,
    message: { error: 'Too many attempts. Try again later.' },
  });
}

// Keep JSON parsing scoped to these endpoints so future webhook routes can use raw bodies.
const json = [
  (req, _res, next) => {
    if (!req.is('application/json')) throw new ApiError(415, 'Send an application/json body.');
    next();
  },
  express.json({ limit: '12kb', inflate: false }),
];

function showUser(req, res) {
  res.json({ user: accounts.publicUser(req.auth.user) });
}

export function accountRoutes(tokens) {
  const routes = express.Router();
  const signedIn = requireAuth(tokens);
  const attempts = throttle(10, true);

  routes.use(['/auth', '/users', '/admin'], (_req, res, next) => {
    res.set('Cache-Control', 'no-store');
    next();
  });
  routes.post('/auth/register', throttle(10), json, async (req, res) => {
    const input = schema.registration.parse(req.body);
    sendSession(req, res, 201, await accounts.register(input, tokens));
  });
  routes.post('/auth/login', attempts, json, async (req, res) => {
    const input = schema.login.parse(req.body);
    sendSession(req, res, 200, await accounts.login(input, tokens));
  });
  routes.get('/auth/session', requireAuth(tokens, { optional: true }), (req, res) => {
    res.json({ user: req.auth ? accounts.publicUser(req.auth.user) : null });
  });
  routes.get('/auth/me', signedIn, showUser);
  routes.post('/auth/logout', signedIn, async (req, res) => {
    await accounts.logout(req.auth);
    clearSession(req, res);
  });
  routes.post('/auth/change-password', signedIn, attempts, json, async (req, res) => {
    await accounts.changePassword(req.auth, schema.passwordChange.parse(req.body));
    clearSession(req, res);
  });

  routes.get('/users/profile', signedIn, showUser);
  routes.put('/users/profile', signedIn, json, async (req, res) => {
    const user = await accounts.updateProfile(req.auth, schema.profile.parse(req.body));
    res.json({ user });
  });

  routes.use('/admin', signedIn, requireRole('admin'));
  routes.get('/admin/me', showUser);
  return routes;
}
