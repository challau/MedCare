import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/forms.dart';
import '../core/store.dart';
import '../core/ui.dart';
import 'addresses.dart';
import 'payment.dart';

final recentOrders = FutureProvider.autoDispose<List<Json>>((ref) async {
  if (ref.watch(sessionProvider) == null) return [];
  final data = await ref.read(apiProvider).request('/orders/my-orders');
  return (data['orders'] as List).cast<Json>();
});

Future<void> showOrders(BuildContext context) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => const _Orders(),
);

class _Orders extends ConsumerStatefulWidget {
  const _Orders();
  @override
  ConsumerState<_Orders> createState() => _OrdersState();
}

class _OrdersState extends ConsumerState<_Orders> {
  String? busy, message;

  Future<void> check(Json item, {bool retry = false}) async {
    if (busy != null) return;
    setState(() {
      busy = item['id'];
      message = null;
    });
    try {
      final api = ref.read(apiProvider);
      var order = await api.post('/payments/status', {'orderId': item['id']});
      if (retry && order['checkout'] != null && mounted) {
        order = await pay(api, order);
      }
      if (!mounted) return;
      if (order['paymentStatus'] == 'paid') {
        final cart = ref.read(basketProvider);
        final lines = order['items'] as List;
        if (lines.length == cart.length &&
            lines.every((l) => cart[l['sku']] == l['quantity'])) {
          ref.read(basketProvider.notifier).clear();
        }
        ref.invalidate(catalogProvider);
      }
      message = paymentMessage(order);
    } on ApiProblem catch (e) {
      message = e.message;
    } finally {
      if (mounted) {
        ref.invalidate(recentOrders);
        setState(() => busy = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(recentOrders);
    return FormPanel(
      title: 'My orders',
      width: 575,
      busy: busy != null,
      child: orders.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Column(
          children: [
            Notice(e.toString(), error: true),
            TextButton(
              onPressed: () => ref.invalidate(recentOrders),
              child: const Text('Retry'),
            ),
          ],
        ),
        data: (list) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (message != null) Notice(message!),
            if (list.isEmpty)
              const Notice(
                'You have no orders yet. Add products to your cart to get started.',
              ),
            for (final item in list)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Order #${item['id'].substring(16).toUpperCase()}',
                            style: type(17, weight: 700),
                          ),
                        ),
                        Text(
                          rupees(item['totalPaise']),
                          style: type(18, weight: 700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${item['status'].replaceAll('_', ' ')}  ·  Payment ${item['paymentStatus']}',
                      style: type(14, color: green, weight: 600),
                    ),
                    const SizedBox(height: 10),
                    for (final line in item['items'])
                      Text(
                        '${line['quantity']} × ${line['name']}',
                        style: type(15),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      formatAddress(item['shippingAddress']),
                      style: type(14, color: muted, height: 1.5),
                    ),
                    if (item['status'] == 'pending') ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: busy == null ? () => check(item) : null,
                            child: Text(
                              busy == item['id'] ? 'Checking…' : 'Check status',
                            ),
                          ),
                          if (item['checkout'] != null)
                            FilledButton(
                              onPressed: busy == null
                                  ? () => check(item, retry: true)
                                  : null,
                              child: const Text('Resume payment'),
                            ),
                        ],
                      ),
                    ],
                    const Divider(height: 24),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
