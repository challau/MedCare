import { sessionToken } from '../auth/web.js';
import { User } from '../models/user.js';
import { ApiError } from './errors.js';

export function sessionFilter({ userId, sessionId }) {
  return { _id: userId, active: true, sessionIds: sessionId };
}

export function requireAuth(tokens, { optional = false } = {}) {
  return async (req, res, next) => {
    const token = sessionToken(req);
    const session = token && await tokens.verify(token);
    const user = session && await User.findOne(sessionFilter(session)).lean();
    if (!user && optional) return next();
    if (!user) {
      res.set('WWW-Authenticate', 'Bearer realm="medcare"');
      throw new ApiError(401, 'Sign in to continue.');
    }
    // Authorization uses current database state, including revocations and role changes.
    req.auth = { ...session, user };
    next();
  };
}

export function requireRole(role) {
  return (req, _res, next) => {
    if (req.auth?.user.role !== role) throw new ApiError(403, 'Insufficient permissions.');
    next();
  };
}
