import { Medicine, Category } from './models/index.js';

// Only inserted in the preview database. Prices in whole INR.
export const products = [
  ['Gentle Skin Cleanser', 'Personal Care', '250 ml', 299, 399, 12],
  ['Glucose Test Strips', 'Diabetic Care', '50 strips', 649, 799, 5],
  ['Vitamin C 500 mg', 'Supplements', '100 tablets', 249, 349, 10],
  ['Blood Pressure Monitor', 'Devices', '1 device with cuff', 1599, 1999, 6],
  ['Baby Body Lotion', 'Baby Care', '200 ml', 199, 249, 8],
  ['Herbal Hair Oil', 'Hair Care', '150 ml', 329, 379, 9],
  ['Adhesive Bandages', 'First Aid', '20 strips', 79, 99, 16],
  ['Daily Multivitamin', 'Supplements', '60 tablets', 359, 449, 5],
  ['Cough Syrup', 'Syrups', '100 ml', 119, 139, 0],
].map(([name, category, pack, price, mrp, stock], image) => ({
  sku: 'MC-' + (101 + image), name, category, pack, price, mrp, stock, image,
}));

export async function seedPreview() {
  // Preserve the existing product IDs and stock used in saved orders.
  if (await Medicine.exists({}) || await Category.exists({})) return;
  const names = [...new Set(products.map((product) => product.category))];
  const categories = await Category.insertMany(names.map((name) => ({
    name, slug: name.toLowerCase().replaceAll(' ', '-'),
  })));
  const ids = new Map(categories.map((category) => [category.name, category._id]));
  const expiryDate = new Date();
  expiryDate.setUTCFullYear(expiryDate.getUTCFullYear() + 1);

  await Medicine.insertMany(products.map((p) => ({
    sku: p.sku, name: p.name, category: ids.get(p.category), pack: p.pack,
    pricePaise: p.mrp * 100, discountedPricePaise: p.price * 100, stock: p.stock,
    assetIndex: p.image, description: 'Sample catalog item for the local storefront.',
    brand: 'MedCare Preview', manufacturer: 'Sample manufacturer',
    prescriptionRequired: p.category === 'Syrups', expiryDate,
  })));
}
