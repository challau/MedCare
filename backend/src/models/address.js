import { Schema, model } from 'mongoose';
import { options, phonePattern, ref, text } from './fields.js';

export const deliveryFields = () => ({
  recipient: text(80),
  phone: { ...text(16), match: phonePattern },
  line1: text(160),
  line2: { type: String, trim: true, maxlength: 160 },
  city: text(80),
  state: text(80),
  postalCode: { ...text(6), match: /^[1-9]\d{5}$/ },
  country: { type: String, required: true, default: 'IN', enum: ['IN'] },
});

const addressSchema = new Schema({
  user: ref('User'),
  ...deliveryFields(),
  isDefault: { type: Boolean, default: false },
}, options);
addressSchema.index({ user: 1, createdAt: -1 });
addressSchema.index({ user: 1 }, { unique: true, partialFilterExpression: { isDefault: true } });

export const Address = model('Address', addressSchema);
