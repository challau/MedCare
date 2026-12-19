import { Schema, model } from 'mongoose';
import { z } from 'zod';
import { options, phonePattern, text } from './fields.js';

export const maxSessions = 5;
export const emailAddress = z.email().max(254);

function omitPrivateFields(_doc, data) {
  delete data.passwordHash;
  delete data.sessionIds;
  return data;
}

const userSchema = new Schema({
  name: { ...text(80), minlength: 2 },
  email: {
    ...text(254), lowercase: true, unique: true,
    validate: (email) => emailAddress.safeParse(email).success,
  },
  phone: { type: String, match: phonePattern, default: null },
  passwordHash: {
    type: String, required: true, select: false,
    match: /^\$2[ab]\$\d{2}\$[./A-Za-z0-9]{53}$/,
  },
  role: { type: String, enum: ['customer', 'admin'], required: true, default: 'customer' },
  active: { type: Boolean, default: true, required: true },
  // Only random JWT identifiers, never raw tokens. Bounded even across repeated logins.
  sessionIds: {
    type: [String], default: [], select: false,
    validate: (ids) => ids.length <= maxSessions,
  },
}, {
  ...options,
  toJSON: { transform: omitPrivateFields },
  toObject: { transform: omitPrivateFields },
});
userSchema.index({ role: 1, createdAt: -1 });

export const User = model('User', userSchema);
