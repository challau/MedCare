import bcrypt from 'bcrypt';
import { randomBytes } from 'node:crypto';
import { User, maxSessions } from '../models/user.js';
import { sessionFilter } from '../middleware/auth.js';
import { ApiError } from '../middleware/errors.js';

const cost = 12;
const dummyHash = bcrypt.hash(randomBytes(32).toString('hex'), cost);

export function publicUser(user) {
  return {
    id: String(user._id), name: user.name, email: user.email,
    phone: user.phone ?? null, role: user.role, createdAt: user.createdAt,
  };
}

export async function newAccount({ name, email, phone, password }, role) {
  const passwordHash = await bcrypt.hash(password, cost);
  return new User({ name, email, phone, passwordHash, role });
}

function response(user, session) {
  return { user: publicUser(user), token: session.token, expiresIn: session.expiresIn };
}

export async function register(input, tokens) {
  const user = await newAccount(input, 'customer');
  const session = await tokens.issue(user.id);
  user.sessionIds = [session.sessionId];
  await user.save();
  return response(user, session);
}

export async function login({ email, password }, tokens) {
  const user = await User.findOne({ email }).select('+passwordHash');
  const valid = await bcrypt.compare(password, user?.passwordHash ?? await dummyHash);
  if (!user?.active || !valid) throw new ApiError(401, 'Invalid email or password.');

  const session = await tokens.issue(user.id);
  // A login racing a password change must never activate a session for the old password.
  const updated = await User.findOneAndUpdate(
    { _id: user._id, active: true, passwordHash: user.passwordHash },
    { $push: { sessionIds: { $each: [session.sessionId], $slice: -maxSessions } } },
    { returnDocument: 'after' },
  );
  if (!updated) throw new ApiError(401, 'Invalid email or password.');
  return response(updated, session);
}

export async function logout(auth) {
  await User.updateOne(sessionFilter(auth), { $pull: { sessionIds: auth.sessionId } });
}

export async function updateProfile(auth, input) {
  const user = await User.findOneAndUpdate(sessionFilter(auth), { $set: input }, {
    returnDocument: 'after', runValidators: true,
  });
  if (!user) throw new ApiError(401, 'Sign in to continue.');
  return publicUser(user);
}

export async function changePassword(auth, { currentPassword, newPassword }) {
  const filter = sessionFilter(auth);
  const user = await User.findOne(filter).select('+passwordHash');
  if (!user) throw new ApiError(401, 'Sign in to continue.');
  if (!await bcrypt.compare(currentPassword, user.passwordHash)) {
    throw new ApiError(403, 'Current password is incorrect.');
  }
  const passwordHash = await bcrypt.hash(newPassword, cost);
  const { matchedCount } = await User.updateOne(
    { ...filter, passwordHash: user.passwordHash },
    { $set: { passwordHash, sessionIds: [] } },
    { runValidators: true },
  );
  if (!matchedCount) throw new ApiError(401, 'Sign in to continue.');
}
