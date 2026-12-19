import 'dart:convert';
import 'dart:js_interop';

import '../core/api.dart';

@JS('medCareCheckout')
external JSPromise<JSString> _checkout(JSString options);

Future<Json?> openCheckout(Json checkout) async {
  try {
    final response = (await _checkout(jsonEncode(checkout).toJS).toDart).toDart;
    if (response.isEmpty) return null;
    return jsonDecode(response) as Json;
  } catch (_) {
    throw const ApiProblem(
      'Razorpay could not open. Check your connection and try again from My orders.',
    );
  }
}
