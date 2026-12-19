import 'package:material_ui/material_ui.dart';

import '../core/store.dart';
import '../core/ui.dart';
import '../shop/grid.dart';
import 'hero.dart';
import 'navigation.dart';

class Home extends StatefulWidget {
  const Home(this.catalog, {super.key});
  final Catalog catalog;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final categoriesKey = GlobalKey();
  bool expanded = false;
  void explore() => Scrollable.ensureVisible(
    categoriesKey.currentContext!,
    duration: const Duration(milliseconds: 450),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    final catalog = widget.catalog;
    final w = MediaQuery.sizeOf(context).width.clamp(0, 1440);
    final phone = w < 760;
    final gap = phone ? 10.0 : 18.0;
    final limit = phone ? 3 : 6;
    final visibleCategories = catalog.categories.take(
      expanded ? catalog.categories.length : limit,
    );
    final deals =
        catalog.products.where((p) => p.price < p.mrp && p.stock > 0).toList()
          ..sort((a, b) => (a.price / a.mrp).compareTo(b.price / b.mrp));
    Widget section(String title, String label, VoidCallback tap) => Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                title,
                style: type(
                  phone ? 25 : 36,
                  weight: 700,
                  spacing: phone ? -.4 : -.7,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Tap(
          onTap: tap,
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                Text(label, style: type(phone ? 13 : 16, weight: 600)),
                const SizedBox(width: 6),
                Icon(Icons.arrow_forward_rounded, size: phone ? 16 : 20),
              ],
            ),
          ),
        ),
      ],
    );
    return SingleChildScrollView(
      child: Column(
        children: [
          StoreHero(catalog: catalog, explore: explore),
          Container(
            key: categoriesKey,
            constraints: const BoxConstraints(maxWidth: 1440),
            padding: EdgeInsets.symmetric(
              horizontal: w * .045,
              vertical: phone ? 24 : 58,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                section(
                  'Shop by Category',
                  expanded ? 'Show less' : 'View all',
                  () {
                    if (catalog.categories.length <= limit) {
                      browse(context);
                      return;
                    }
                    setState(() => expanded = !expanded);
                  },
                ),
                SizedBox(height: phone ? 16 : 32),
                LayoutBuilder(
                  builder: (context, box) {
                    final size = (box.maxWidth - (limit - 1) * gap) / limit;
                    return Wrap(
                      spacing: gap,
                      runSpacing: 20,
                      children: [
                        for (final c in visibleCategories)
                          SizedBox(
                            width: size,
                            child: Tap(
                              onTap: () => browse(context, category: c),
                              child: Column(
                                children: [
                                  SizedBox.square(
                                    dimension: size,
                                    child: PictureBox(
                                      catalog.products.firstWhere(
                                        (p) => p.category == c,
                                      ),
                                      padding: .13,
                                    ),
                                  ),
                                  SizedBox(height: phone ? 10 : 16),
                                  Text(
                                    c,
                                    style: type(
                                      phone
                                          ? 13
                                          : w < 940
                                          ? 14
                                          : 17,
                                      weight: 500,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                SizedBox(height: phone ? 44 : 66),
                section(
                  'Today’s best deals',
                  'View all',
                  () => browse(context),
                ),
                SizedBox(height: phone ? 16 : 32),
                if (deals.isNotEmpty)
                  ProductGrid(deals.take(4).toList())
                else
                  Text(
                    'No deals available right now.',
                    style: type(16, color: muted),
                  ),
              ],
            ),
          ),
          Footer(catalog.preview),
        ],
      ),
    );
  }
}
