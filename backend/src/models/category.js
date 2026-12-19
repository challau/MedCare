import { Schema, model } from 'mongoose';
import { options, text } from './fields.js';

const categorySchema = new Schema({
  name: text(80),
  slug: { ...text(100), lowercase: true, unique: true, match: /^[a-z0-9]+(?:-[a-z0-9]+)*$/ },
  description: { type: String, trim: true, maxlength: 600 },
}, options);
categorySchema.index({ name: 1 }, { unique: true, collation: { locale: 'en', strength: 2 } });

export const Category = model('Category', categorySchema);
