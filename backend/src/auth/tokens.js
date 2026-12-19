import { randomBytes, randomUUID } from 'node:crypto';
import { SignJWT, jwtVerify, errors } from 'jose';

const algorithm = 'HS256';
const issuer = 'medcare-api';
const audience = 'medcare-storefront';
const expiresIn = 3600;

export function createTokenService({ preview, jwtSecret }) {
  if (!preview && !/^[0-9a-f]{64}$/i.test(jwtSecret ?? '')) {
    throw new Error('Set JWT_SECRET to 32 random bytes encoded as 64 hex characters.');
  }
  // A preview never uses the persistent installation's signing key.
  const key = preview ? randomBytes(32) : Buffer.from(jwtSecret, 'hex');

  async function issue(userId) {
    const sessionId = randomUUID();
    const now = Math.floor(Date.now() / 1000);
    const token = await new SignJWT({})
      .setProtectedHeader({ alg: algorithm, typ: 'JWT' })
      .setSubject(userId).setJti(sessionId)
      .setIssuer(issuer).setAudience(audience)
      .setIssuedAt(now).setExpirationTime(now + expiresIn).sign(key);
    return { sessionId, token, expiresIn };
  }

  async function verify(token) {
    try {
      const { payload } = await jwtVerify(token, key, {
        algorithms: [algorithm], typ: 'JWT', issuer, audience, maxTokenAge: expiresIn,
        requiredClaims: ['sub', 'jti', 'exp', 'iat'],
      });
      if (typeof payload.sub !== 'string' || !/^[a-f0-9]{24}$/.test(payload.sub) ||
          typeof payload.jti !== 'string' || !/^[a-f0-9-]{36}$/.test(payload.jti)) {
        return null;
      }
      return { userId: payload.sub, sessionId: payload.jti };
    } catch (error) {
      if (error instanceof errors.JOSEError) return null;
      throw error;
    }
  }

  return { issue, verify };
}
