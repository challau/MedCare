import { Router } from 'express';
import { z } from 'zod';
import { Address } from '../models/address.js';
import { ApiError } from '../middleware/errors.js';

export const objectId = z.string().regex(/^[a-f\d]{24}$/i);
const text = (max) => z.string().trim().min(1).max(max).regex(/^[^\p{Cc}]+$/u);
const input = z.strictObject({
  recipient: text(80).min(2),
  phone: z.string().trim().regex(/^(?:\+91)?[6-9]\d{9}$/, 'Enter a 10-digit Indian mobile number.')
    .transform((value) => '+91' + value.slice(-10)),
  line1: text(160), line2: text(160).optional(),
  city: text(80), state: text(80),
  postalCode: z.string().trim().regex(/^[1-9]\d{5}$/, 'Enter a six-digit PIN code.'),
  country: z.literal('IN').default('IN'),
});

export function delivery(address) {
  const { recipient, phone, line1, line2, city, state, postalCode, country } = address;
  return { recipient, phone, line1, line2, city, state, postalCode, country };
}

function present(address) {
  if (!address) throw new ApiError(404, 'Delivery address not found.');
  return { id: String(address._id), ...delivery(address) };
}

export const addresses = Router();
const owner = (req) => ({ user: req.auth.userId, _id: objectId.parse(req.params.id) });

addresses.get('/', async (req, res) => {
  const records = await Address.find({ user: req.auth.userId }).sort({ updatedAt: -1 }).lean();
  res.json({ addresses: records.map(present) });
});
addresses.post('/', async (req, res) => {
  const record = await Address.create({ ...input.parse(req.body), user: req.auth.userId });
  res.status(201).json({ address: present(record) });
});
addresses.put('/:id', async (req, res) => {
  const values = input.parse(req.body);
  const record = await Address.findOneAndUpdate(owner(req),
    { $set: values, ...(!values.line2 && { $unset: { line2: 1 } }) },
    { runValidators: true, returnDocument: 'after' });
  res.json({ address: present(record) });
});
addresses.delete('/:id', async (req, res) => {
  const { deletedCount } = await Address.deleteOne(owner(req));
  if (!deletedCount) throw new ApiError(404, 'Delivery address not found.');
  res.sendStatus(204);
});
