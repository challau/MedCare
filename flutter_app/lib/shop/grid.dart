import 'package:material_ui/material_ui.dart';

import '../core/store.dart';
import '../core/ui.dart';
import 'dialogs.dart';

class ProductGrid extends StatelessWidget {
  const ProductGrid(this.products, {super.key});
  final List<Product> products;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 930
          ? 4
          : box.maxWidth >= 625
          ? 3
          : 2;
      final gap = box.maxWidth < 625 ? 12.0 : 24.0;
      final width = (box.maxWidth - (columns - 1) * gap) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: 32,
        children: [
          for (final p in products)
            SizedBox(
              width: width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Tap(
                    onTap: () => showProduct(context, p),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: width,
                          height: width * .93,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              PictureBox(p, padding: .14),
                              if (p.price < p.mrp)
                                Positioned(
                                  top: 10,
                                  left: 10,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(15),
                                      color: lime,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 5,
                                    ),
                                    child: Text(
                                      '${(100 - (p.price / p.mrp * 100)).round()}% off',
                                      style: type(12, weight: 700),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: width < 200 ? 42 : 48,
                          child: Text(
                            p.name,
                            style: type(width < 200 ? 16 : 19, weight: 700),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(p.pack, style: type(14, color: muted)),
                        const SizedBox(height: 6),
                        Price(p),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  BuyButton(p),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class Footer extends StatelessWidget {
  const Footer(this.preview, {super.key});
  final bool preview;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: snow,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
    child: Column(
      children: [
        const Mark(size: 19),
        const SizedBox(height: 10),
        Text(
          preview
              ? 'Storefront preview · Sample products, prices and ratings. Test checkout only.'
              : 'MedCare · Razorpay test mode',
          style: type(14, color: muted),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}
