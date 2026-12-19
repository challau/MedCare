import mongoose from 'mongoose';
import { Medicine } from './models/index.js';

// Keep the web client's Phase 1 representation stable while the full product API is pending.
export async function readCatalog() {
  const rows = await Medicine.find({ assetIndex: { $gte: 0 }, expiryDate: { $gt: new Date() } })
    .select('sku name category pack pricePaise discountedPricePaise stock assetIndex')
    .sort({ assetIndex: 1, sku: 1 }).limit(100)
    .populate('category', 'name').lean();

  if (rows.length === 0 && !(await Medicine.exists({}))) {
    // Read-only fallback for installations that populated the old collection.
    return mongoose.connection.collection('previewproducts').find({}, {
      projection: { _id: 0, sku: 1, name: 1, category: 1, pack: 1, price: 1, mrp: 1, stock: 1, image: 1 },
    }).sort({ image: 1 }).limit(100).toArray();
  }

  return rows.filter((row) => row.category).map((row) => ({
    sku: row.sku, name: row.name, category: row.category.name, pack: row.pack,
    price: (row.discountedPricePaise ?? row.pricePaise) / 100,
    mrp: row.pricePaise / 100, stock: row.stock, image: row.assetIndex,
  }));
}
