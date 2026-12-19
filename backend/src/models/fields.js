import { Schema } from 'mongoose';

export const options = { timestamps: true, strict: 'throw' };
export const phonePattern = /^\+?[1-9]\d{7,14}$/;

export const text = (maxlength) => ({ type: String, required: true, trim: true, maxlength });
export const ref = (model) => ({ type: Schema.Types.ObjectId, ref: model, required: true });
export const integer = (min = 0) => ({
  type: Number, required: true, min, validate: Number.isSafeInteger,
});

// A cart or order has a single line for each medicine, with a positive quantity.
export const lineFields = () => ({ medicine: ref('Medicine'), quantity: integer(1) });
export const uniqueLines = (items) =>
  items.every((item) => item?.medicine != null) &&
  new Set(items.map((item) => String(item.medicine))).size === items.length;
