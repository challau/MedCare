import { Address } from './address.js';
import { Cart } from './cart.js';
import { Category } from './category.js';
import { Medicine } from './medicine.js';
import { Order } from './order.js';
import { Payment } from './payment.js';
import { User } from './user.js';

export { Address, Cart, Category, Medicine, Order, Payment, User };

// In particular, registration must not accept traffic before the email index is ready.
export async function initializeModels() {
  await Promise.all([Address, Cart, Category, Medicine, Order, Payment, User].map((m) => m.init()));
}
