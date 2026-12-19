import { ApiError } from '../middleware/errors.js';

const cookieName = 'medcare_session';
const cookieOptions = {
  httpOnly: true, sameSite: 'strict', path: '/api',
  secure: process.env.NODE_ENV === 'production' || process.env.COOKIE_SECURE === 'true',
};

// Cookie authorization is opt-in. Cross-origin HTML form posts cannot set this header.
export function browserClient(req, _res, next) {
  if (req.get('X-MedCare-Client') === 'web') {
    const origin = req.get('Origin');
    const host = req.get('host');
    if (origin && origin !== 'https://' + host && origin !== 'http://' + host &&
        origin !== (process.env.WEB_ORIGIN || 'http://localhost:8080')) {
      throw new ApiError(403, 'Origin not allowed.');
    }
    req.web = true;
  }
  next();
}

export function sessionToken(req) {
  if (req.get('Authorization')) return /^Bearer +([^\s]+)$/i.exec(req.get('Authorization'))?.[1];
  if (!req.web) return null;
  return req.get('Cookie')?.split(/;\s*/).find((c) => c.startsWith(cookieName + '='))?.slice(cookieName.length + 1);
}

export function sendSession(req, res, status, session) {
  if (!req.web) return res.status(status).json(session);
  const { token, ...body } = session;
  res.cookie(cookieName, token, { ...cookieOptions, maxAge: session.expiresIn * 1000 });
  return res.status(status).json(body);
}

export function clearSession(req, res) {
  if (req.web) res.clearCookie(cookieName, cookieOptions);
  res.sendStatus(204);
}
