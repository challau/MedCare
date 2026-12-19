import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/ui.dart';
import '../core/forms.dart';
import 'address_form.dart';

final addressBook = FutureProvider.autoDispose<List<Json>>((ref) async {
  if (ref.watch(sessionProvider) == null) return [];
  final result = await ref.read(apiProvider).request('/addresses');
  return (result['addresses'] as List).cast<Json>();
});

String formatAddress(Json address) => [
  address['line1'],
  if (address['line2'] != null) address['line2'],
  address['city'],
  '${address['state']} ${address['postalCode']}',
  'India',
].join(', ');

Future<void> showAddresses(BuildContext context) => showDialog<void>(
  context: context,
  builder: (_) =>
      const FormPanel(title: 'My addresses', width: 515, child: AddressList()),
);

class AddressList extends ConsumerWidget {
  const AddressList({
    super.key,
    this.selected,
    this.onSelect,
    this.enabled = true,
  });
  final String? selected;
  final ValueChanged<String>? onSelect;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addresses = ref.watch(addressBook);
    Future<void> edit([Json? current]) async {
      final saved = await editAddress(context, address: current);
      if (saved != null && context.mounted) {
        ref.invalidate(addressBook);
        onSelect?.call(saved['id']);
      }
    }

    Future<void> remove(Json address) async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Remove address?'),
          content: Text(formatAddress(address)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Keep'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      try {
        await ref
            .read(apiProvider)
            .request('/addresses/${address['id']}', method: 'DELETE');
        if (context.mounted) ref.invalidate(addressBook);
      } on ApiProblem catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }

    if (ref.watch(sessionProvider) == null) {
      return const Notice('Please log in again to see your addresses.');
    }
    return addresses.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Column(
        children: [
          Notice(e.toString(), error: true),
          TextButton(
            onPressed: () => ref.invalidate(addressBook),
            child: const Text('Retry'),
          ),
        ],
      ),
      data: (list) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'Add an address to choose where your order goes.',
                style: type(15, color: muted, height: 1.4),
              ),
            ),
          for (final address in list)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: selected == address['id']
                    ? const Color(0xfff0faf6)
                    : Colors.white,
                border: Border.all(
                  color: selected == address['id']
                      ? green
                      : const Color(0xffd9e3df),
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Tap(
                onTap: () {
                  if (enabled) {
                    if (onSelect == null) {
                      edit(address);
                    } else {
                      onSelect!(address['id']);
                    }
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 10, 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (onSelect != null) ...[
                            Icon(
                              selected == address['id']
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              color: green,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: Text(
                              address['recipient'],
                              style: type(16, weight: 700),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Text(
                        formatAddress(address),
                        style: type(14, color: muted, height: 1.45),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(address['phone'], style: type(14)),
                          ),
                          IconButton(
                            tooltip: 'Edit address',
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 20,
                              color: green,
                            ),
                            onPressed: enabled ? () => edit(address) : null,
                          ),
                          IconButton(
                            tooltip: 'Remove address',
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: muted,
                            ),
                            onPressed: enabled ? () => remove(address) : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: enabled ? () => edit() : null,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: green),
              minimumSize: const Size(0, 46),
            ),
            icon: const Icon(Icons.add_location_alt_outlined, size: 20),
            label: const Text('Add address'),
          ),
        ],
      ),
    );
  }
}
