import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/store.dart';
import '../core/forms.dart';
import '../checkout/checkout.dart';
import '../core/ui.dart';

Future<void> _panel(BuildContext context, String title, Widget content) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.all(14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 465),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(title, style: type(23, weight: 700))),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                content,
              ],
            ),
          ),
        ),
      ),
    );

void showCity(BuildContext context) => _panel(
  context,
  'Select location',
  Consumer(
    builder: (context, ref, _) => Column(
      children: [
        for (final city in [
          'Bengaluru',
          'Chennai',
          'Delhi',
          'Hyderabad',
          'Kolkata',
          'Mumbai',
          'Pune',
        ])
          ListTile(
            leading: const Icon(Icons.location_on_outlined),
            title: Text(city),
            selected: ref.watch(cityProvider) == city,
            trailing: ref.watch(cityProvider) == city
                ? const Icon(Icons.check)
                : null,
            onTap: () {
              ref.read(cityProvider.notifier).select(city);
              Navigator.pop(context);
            },
          ),
      ],
    ),
  ),
);

void showPrescription(BuildContext context) =>
    _panel(context, 'Upload prescription', const _FileSelection());

class _FileSelection extends StatefulWidget {
  const _FileSelection();
  @override
  State<_FileSelection> createState() => _FileSelectionState();
}

class _FileSelectionState extends State<_FileSelection> {
  String? name, error;
  bool busy = false;
  Future<void> pick() async {
    const formats = ['pdf', 'jpg', 'jpeg', 'png'];
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: formats,
      );
      if (file == null) return;
      final size = await file.length();
      if (!formats.contains(file.extension?.toLowerCase()) ||
          size == null ||
          size <= 0 ||
          size > 5 * 1024 * 1024) {
        error = 'Choose a valid PDF, JPG or PNG up to 5 MB.';
      } else {
        name = file.name;
      }
    } catch (_) {
      error = 'Unable to open this file. Try again.';
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Use a sample file only. This preview checks your selection on this device. No file is sent to a pharmacy.',
        style: type(15, height: 1.5, color: muted),
      ),
      const SizedBox(height: 18),
      if (name != null)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.description_outlined, color: green),
          title: Text(name!),
          subtitle: const Text('Selected locally'),
          trailing: IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => setState(() {
              name = null;
              error = null;
            }),
          ),
        ),
      if (error != null)
        Text(error!, style: type(14, color: Colors.red.shade800)),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: busy ? null : pick,
        icon: const Icon(Icons.attach_file),
        label: Text(name == null ? 'Choose file' : 'Replace file'),
      ),
      const SizedBox(height: 10),
      const Text('PDF, JPG or PNG up to 5 MB', textAlign: TextAlign.center),
    ],
  );
}

void showProduct(BuildContext context, Product product) => _panel(
  context,
  'Product details',
  Consumer(
    builder: (context, ref, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 210, child: PictureBox(product)),
        const SizedBox(height: 20),
        Text(product.category, style: type(14, color: green, weight: 700)),
        Text(product.name, style: type(25, weight: 700)),
        Text(
          '${product.pack}  ·  ${product.stock > 0 ? 'In stock' : 'Out of stock'}',
          style: type(15, color: muted),
        ),
        const SizedBox(height: 16),
        Price(product),
        const SizedBox(height: 18),
        BuyButton(product),
      ],
    ),
  ),
);

class Price extends StatelessWidget {
  const Price(this.p, {super.key});
  final Product p;
  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 10,
    children: [
      Text('₹${p.price}', style: type(20, weight: 700)),
      if (p.mrp > p.price)
        Text(
          '₹${p.mrp}',
          style: type(
            15,
            color: muted,
          ).copyWith(decoration: TextDecoration.lineThrough),
        ),
    ],
  );
}

class BuyButton extends ConsumerWidget {
  const BuyButton(this.product, {super.key});
  final Product product;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quantity = ref.watch(basketProvider)[product.sku] ?? 0;
    void set(int amount) =>
        ref.read(basketProvider.notifier).set(product, amount);
    if (quantity == 0) {
      return FilledButton(
        onPressed: product.stock > 0 ? () => set(1) : null,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: Text(product.stock > 0 ? 'Add to cart' : 'Out of stock'),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: snow,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Decrease quantity',
            onPressed: () => set(quantity - 1),
            icon: const Icon(Icons.remove, size: 18),
          ),
          Text('$quantity', style: type(16, weight: 700)),
          IconButton(
            tooltip: 'Increase quantity',
            onPressed: quantity >= product.stock
                ? null
                : () => set(quantity + 1),
            icon: const Icon(Icons.add, size: 18),
          ),
        ],
      ),
    );
  }
}

void showBasket(BuildContext context, Catalog catalog) => _panel(
  context,
  'Your cart',
  Consumer(
    builder: (ctx, ref, _) {
      final basket = ref.watch(basketProvider);
      final items = catalog.products.where((p) => basket.containsKey(p.sku));
      final total = items.fold<int>(
        0,
        (sum, p) => sum + basket[p.sku]! * p.price,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (items.isEmpty) ...[
            const Icon(Icons.shopping_basket_outlined, color: green, size: 54),
            const SizedBox(height: 16),
            Text(
              'Your cart is empty',
              textAlign: TextAlign.center,
              style: type(18, weight: 600),
            ),
          ],
          for (final p in items) ...[
            Row(
              children: [
                SizedBox.square(dimension: 68, child: PictureBox(p)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: type(16, weight: 700)),
                      Text(p.pack, style: type(14, color: muted)),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => ref.read(basketProvider.notifier).set(p, 0),
                  tooltip: 'Remove ${p.name}',
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(width: 138, child: BuyButton(p)),
                Text(
                  '₹${p.price * basket[p.sku]!}',
                  style: type(18, weight: 700),
                ),
              ],
            ),
            const Divider(height: 30),
          ],
          if (items.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Subtotal', style: type(18, weight: 700)),
                Text('₹$total', style: type(22, weight: 700)),
              ],
            ),
            const SizedBox(height: 12),
            PrimaryAction('Checkout', () async {
              await beginCheckout(ctx, ref);
              if (ctx.mounted && ref.read(basketProvider).isEmpty) {
                Navigator.pop(ctx);
              }
            }),
          ],
          const SizedBox(height: 8),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.go('/shop');
            },
            child: const Text('Continue shopping'),
          ),
        ],
      );
    },
  ),
);
