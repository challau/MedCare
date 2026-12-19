import { Schema, model } from 'mongoose';
import { integer, options, ref, text } from './fields.js';

const medicineSchema = new Schema({
  sku: { ...text(60), uppercase: true, unique: true, match: /^[A-Z0-9_-]+$/ },
  name: text(160),
  description: text(4000),
  category: ref('Category'),
  brand: text(120),
  manufacturer: text(160),
  pack: text(80),
  pricePaise: integer(1),
  discountedPricePaise: { ...integer(1), required: false },
  stock: integer(),
  prescriptionRequired: { type: Boolean, required: true },
  expiryDate: { type: Date, required: true },
  imageUrl: {
    type: String, maxlength: 2048, trim: true,
    validate: (url) => url.startsWith('https://') && URL.canParse(url),
    required() { return this.assetIndex == null; },
  },
  // The Phase 1 storefront can display nine bundled images and whole rupees.
  assetIndex: { ...integer(), required: false, max: 8 },
}, options);

medicineSchema.pre('validate', function () {
  if (this.discountedPricePaise != null && this.discountedPricePaise > this.pricePaise) {
    this.invalidate('discountedPricePaise', 'Discounted price exceeds the list price.');
  }
  if (this.assetIndex != null) {
    for (const field of ['pricePaise', 'discountedPricePaise']) {
      if (this[field] != null && this[field] % 100 !== 0) {
        this.invalidate(field, 'Bundled catalog items require whole rupees.');
      }
    }
  }
});
medicineSchema.index({ category: 1, name: 1 });
medicineSchema.index({ name: 'text', brand: 'text' });
medicineSchema.index({ expiryDate: 1 });
medicineSchema.index({ createdAt: -1 });

export const Medicine = model('Medicine', medicineSchema);
