import { Schema, model } from 'mongoose';
import { lineFields, options, ref, uniqueLines } from './fields.js';

const cartSchema = new Schema({
  user: { ...ref('User'), unique: true },
  items: {
    type: [new Schema(lineFields(), { strict: 'throw' })],
    default: [], required: true, validate: uniqueLines,
  },
}, options);

export const Cart = model('Cart', cartSchema);
