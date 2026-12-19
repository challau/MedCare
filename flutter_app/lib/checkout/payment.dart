import '../core/api.dart';
import 'unsupported_payment.dart'
    if (dart.library.js_interop) 'browser_payment.dart';

String rupees(int amount) =>
    '₹${(amount / 100).toStringAsFixed(amount % 100 == 0 ? 0 : 2)}';

String paymentMessage(Json order) {
  if (order['status'] == 'payment_review') {
    return 'Payment received after the reservation expired. Contact the store for review. Do not pay again.';
  }
  if (order['status'] == 'cancelled') {
    return 'Reservation expired. Please start checkout again.';
  }
  if (order['status'] == 'confirmed') {
    return 'Test payment verified. Your order is confirmed.';
  }
  if (order['paymentStatus'] == 'authorized') {
    return 'Payment authorized. Check My orders for confirmation. Do not pay again.';
  }
  if (order['paymentStatus'] == 'failed') {
    return 'Payment failed. Retry from My orders.';
  }
  return 'Payment is pending. Check My orders before trying again.';
}

Future<Json> pay(Api api, Json order) async {
  final checkout = order['checkout'];
  if (checkout == null) return order;
  final proof = await openCheckout(checkout);
  if (proof == null) {
    return api.post('/payments/status', {'orderId': order['id']});
  }
  try {
    return await api.post('/payments/verify', proof);
  } on ApiProblem {
    throw const ApiProblem(
      'Payment confirmation is pending. Check My orders before paying again.',
    );
  }
}
