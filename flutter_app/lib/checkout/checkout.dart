import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../account/auth_dialog.dart';
import '../core/api.dart';
import '../core/forms.dart';
import '../core/store.dart';
import '../core/ui.dart';
import 'addresses.dart';
import 'orders.dart';
import 'payment.dart';

Future<void> beginCheckout(BuildContext context, WidgetRef ref) async {
  if (ref.read(sessionProvider) == null &&
      !await showAuth(context, checkout: true)) {
    return;
  }
  if (!context.mounted) return;
  final viewOrders = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _Checkout(),
  );
  if (context.mounted && viewOrders == true) await showOrders(context);
}

final _quote = FutureProvider.autoDispose<Json>((ref) async {
  final basket = ref.watch(basketProvider);
  if (basket.isEmpty) throw const ApiProblem('Your cart is empty.');
  return ref.read(apiProvider).post('/checkout/quote', {
    'items': [
      for (final entry in basket.entries)
        {'sku': entry.key, 'quantity': entry.value},
    ],
  });
});

class _Checkout extends ConsumerStatefulWidget {
  const _Checkout();
  @override
  ConsumerState<_Checkout> createState() => _CheckoutState();
}

class _CheckoutState extends ConsumerState<_Checkout> {
  String? selected, error;
  Json? result;
  bool busy = false;

  Future<void> submit(Json quote, String addressId) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final order = await api.post('/payments/create-order', {
        'addressId': addressId,
        'idempotencyKey': quote['idempotencyKey'],
        'expectedTotalPaise': quote['totalPaise'],
        'items': [
          for (final row in quote['items'])
            {'sku': row['sku'], 'quantity': row['quantity']},
        ],
      });
      if (!mounted) return;
      final verified = await pay(api, order);
      if (!mounted) return;
      result = verified;
      if (verified['paymentStatus'] == 'paid') {
        ref.read(basketProvider.notifier).clear();
        ref.invalidate(catalogProvider);
      }
    } on ApiProblem catch (e) {
      error = e.message;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void setup() => showDialog<void>(
    context: context,
    builder: (_) => const FormPanel(
      title: 'Razorpay test setup',
      subtitle: 'For the store owner',
      child: SelectableText(
        'Add RAZORPAY_KEY_ID and RAZORPAY_KEY_SECRET from your Razorpay test account to backend/.env, then restart the server. Use a key ID starting with rzp_test_.\n\nConfigure RAZORPAY_WEBHOOK_SECRET separately for webhooks. No payment has been requested.',
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final receipt = result;
    if (receipt != null) {
      final confirmed = receipt['status'] == 'confirmed';
      return FormPanel(
        title: confirmed ? 'Order confirmed' : 'Order update',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              confirmed
                  ? Icons.check_circle_outline_rounded
                  : Icons.schedule_rounded,
              size: 56,
              color: green,
            ),
            const SizedBox(height: 16),
            Text(
              paymentMessage(receipt),
              style: type(16),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Text(
              'Order #${receipt['id'].substring(16).toUpperCase()}  ·  ${rupees(receipt['totalPaise'])}',
              style: type(17, weight: 700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            PrimaryAction('View my orders', () => Navigator.pop(context, true)),
          ],
        ),
      );
    }
    if (ref.watch(sessionProvider) == null) {
      return const FormPanel(
        title: 'Checkout',
        child: Notice(
          'Your session ended. Please close checkout and log in again.',
        ),
      );
    }
    final prices = ref.watch(_quote);
    final list = ref.watch(addressBook).value ?? <Json>[];
    final addressId =
        list.where((a) => a['id'] == selected).firstOrNull?['id'] ??
        list.firstOrNull?['id'];
    return FormPanel(
      title: 'Checkout',
      busy: busy,
      width: 910,
      child: prices.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Column(
          children: [
            Notice(e.toString(), error: true),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('My orders'),
                ),
                TextButton(
                  onPressed: () => ref.invalidate(_quote),
                  child: const Text('Refresh'),
                ),
              ],
            ),
          ],
        ),
        data: (data) {
          final enabled = data['razorpayAvailable'] == true && kIsWeb;
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _step('1', 'Delivery address'),
              const SizedBox(height: 14),
              AddressList(
                selected: addressId,
                enabled: !busy,
                onSelect: (v) => setState(() => selected = v),
              ),
              const SizedBox(height: 24),
              _step('2', 'Payment'),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: green),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.radio_button_checked,
                      color: green,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Razorpay', style: type(17, weight: 700)),
                          const SizedBox(height: 4),
                          Text(
                            'UPI, cards and netbanking',
                            style: type(14, color: muted),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.lock_outline_rounded,
                      color: green,
                      size: 20,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                enabled ? 'Test mode only. Enter payment details on Razorpay.' : 'Test payments are unavailable until the store connects Razorpay.',
                style: type(14, color: muted, height: 1.4),
              ),
            ],
          );
          final summary = _Summary(
            data,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (error != null) ...[
                  Notice(error!, error: true),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => Navigator.pop(context, true),
                        child: const Text('My orders'),
                      ),
                      TextButton(
                        onPressed: busy ? null : () => ref.invalidate(_quote),
                        child: const Text('Refresh total'),
                      ),
                    ],
                  ),
                ],
                PrimaryAction(
                  'Pay ${rupees(data['totalPaise'])} with Razorpay',
                  enabled && addressId != null
                      ? () => submit(data, addressId)
                      : null,
                  busy: busy,
                  icon: Icons.lock_outline_rounded,
                ),
                if (!enabled)
                  TextButton(
                    onPressed: setup,
                    child: const Text('Razorpay test setup'),
                  ),
                if (addressId == null && enabled) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Choose an address to pay.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          );
          return LayoutBuilder(
            builder: (_, box) => box.maxWidth < 680
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [details, const SizedBox(height: 22), summary],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: details),
                      const SizedBox(width: 32),
                      Expanded(child: summary),
                    ],
                  ),
          );
        },
      ),
    );
  }

  Widget _step(String n, String label) => Row(
    children: [
      CircleAvatar(
        radius: 13,
        backgroundColor: green,
        child: Text(n, style: type(14, color: Colors.white, weight: 700)),
      ),
      const SizedBox(width: 10),
      Expanded(child: Text(label, style: type(19, weight: 700))),
    ],
  );
}

class _Summary extends ConsumerWidget {
  const _Summary(this.data, {required this.child});
  final Json data;
  final Widget child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(catalogProvider).value?.products ?? [];
    return Container(
      decoration: BoxDecoration(
        color: snow,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 420 ? 14 : 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Order summary', style: type(20, weight: 700)),
          const SizedBox(height: 20),
          for (final row in data['items'])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  if (products.any((p) => p.sku == row['sku'])) ...[
                    SizedBox.square(
                      dimension: 48,
                      child: PictureBox(
                        products.firstWhere((p) => p.sku == row['sku']),
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(row['name'], style: type(15, weight: 600)),
                        Text(
                          'Qty ${row['quantity']}',
                          style: type(13, color: muted),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    rupees(row['unitPricePaise'] * row['quantity']),
                    style: type(15, weight: 700),
                  ),
                ],
              ),
            ),
          const Divider(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Delivery', style: type(15)),
              Text(
                data['deliveryFeePaise'] == 0
                    ? 'Free'
                    : rupees(data['deliveryFeePaise']),
                style: type(15, color: green, weight: 700),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total', style: type(18, weight: 700)),
              Text(rupees(data['totalPaise']), style: type(22, weight: 700)),
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}
