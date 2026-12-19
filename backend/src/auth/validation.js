import { z } from 'zod';
import { phonePattern } from '../models/fields.js';
import { emailAddress } from '../models/user.js';

const name = z.string().trim().min(2).max(80).refine(
  (value) => value.isWellFormed() && !/\p{Cc}/u.test(value), 'Invalid name.',
);
const email = z.string().trim().toLowerCase().pipe(emailAddress);
const phone = z.string().trim().regex(phonePattern, 'Enter 8–15 digits with an optional + prefix.');
const password = z.string().min(1)
  .refine((value) => value.isWellFormed() && !value.includes('\0'), 'Invalid password characters.')
  .refine((value) => Buffer.byteLength(value, 'utf8') <= 72, 'Password must fit in 72 UTF-8 bytes.');
const newPassword = password.refine(
  (value) => Array.from(value).length >= 15 && value.trim().length > 0,
  'Use at least 15 characters, including a non-space character.',
);

export const registration = z.strictObject({ name, email, phone: phone.optional(), password: newPassword });
export const login = z.strictObject({ email, password });
export const profile = z.strictObject({
  name: name.optional(), phone: phone.nullable().optional(),
}).refine((value) => Object.keys(value).length > 0, 'Provide a name or phone number.');
export const passwordChange = z.strictObject({
  currentPassword: password, newPassword,
}).refine((value) => value.newPassword !== value.currentPassword, {
  path: ['newPassword'], message: 'Choose a different password.',
});
