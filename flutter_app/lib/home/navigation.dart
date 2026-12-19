import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../account/controls.dart';
import '../core/store.dart';
import '../core/ui.dart';
import '../shop/dialogs.dart';

void browse(BuildContext context, {String? category, String? query}) =>
    context.go(
      Uri(
        path: '/shop',
        queryParameters: {'category': ?category, 'q': ?query},
      ).toString(),
    );

class StoreHeader extends ConsumerWidget {
  const StoreHeader({super.key, required this.catalog});
  final Catalog catalog;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = MediaQuery.sizeOf(context).width;
    final compact = w < 1150;
    final mobile = w < 760;
    final narrow = w < 378;
    final logo = Tap(
      onTap: () => context.go('/'),
      child: Mark(size: mobile ? (w < 410 ? 16 : 18) : 22),
    );
    final city = ref.watch(cityProvider);
    final basket = ref.watch(basketProvider);
    final count = basket.values.fold(0, (a, b) => a + b);
    final gap = SizedBox(width: w >= 1350 ? 18 : 9);
    return Container(
      height: mobile ? 100 : 72,
      padding: EdgeInsets.symmetric(horizontal: mobile ? 6 : 18),
      decoration: BoxDecoration(
        color: const Color(0xfff7f9f9),
        borderRadius: BorderRadius.circular(mobile ? 14 : 22),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: mobile ? 50 : 68,
            child: Row(
              children: [
                if (compact)
                  PopupMenuButton<String>(
                    tooltip: 'Menu',
                    icon: const Icon(Icons.menu_rounded),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 200,
                      maxHeight: 440,
                    ),
                    onSelected: (choice) {
                      switch (choice) {
                        case 'city':
                          showCity(context);
                        case 'shop':
                          browse(context);
                        default:
                          browse(context, category: choice);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'city',
                        child: Text('Location · $city'),
                      ),
                      const PopupMenuItem(
                        value: 'shop',
                        child: Text('All products'),
                      ),
                      const PopupMenuDivider(),
                      for (final c in catalog.categories)
                        PopupMenuItem(value: c, child: Text(c)),
                    ],
                  ),
                if (mobile)
                  Expanded(
                    child: FittedBox(fit: BoxFit.scaleDown, child: logo),
                  )
                else
                  logo,
                if (!compact) ...[
                  SizedBox(width: w >= 1350 ? 25 : 14),
                  PopupMenuButton<String>(
                    tooltip: 'Browse categories',
                    onSelected: (value) =>
                        browse(context, category: value == '*' ? null : value),
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: '*',
                        child: Text('All products'),
                      ),
                      for (final c in catalog.categories)
                        PopupMenuItem(value: c, child: Text(c)),
                    ],
                    child: Row(
                      children: [
                        Text('All Categories', style: type(14)),
                        const SizedBox(width: 5),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                      ],
                    ),
                  ),
                ],
                if (!mobile) ...[
                  gap,
                  Expanded(child: _Search(catalog)),
                  gap,
                ] else ...[
                  IconButton(
                    tooltip: 'Search',
                    onPressed: () => browse(context, query: ''),
                    icon: const Icon(Icons.search_rounded),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 36,
                      height: 44,
                    ),
                  ),
                ],
                if (!compact) ...[
                  Tap(
                    onTap: () => showCity(context),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 23),
                        const SizedBox(width: 10),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Select location', style: type(13)),
                            Row(
                              children: [
                                Text(city, style: type(16, weight: 700)),
                                const SizedBox(width: 4),
                                const Icon(Icons.expand_more, size: 16),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  gap,
                ],
                IconButton(
                  onPressed: () => showBasket(context, catalog),
                  tooltip: 'Shopping cart',
                  icon: Badge(
                    label: Text('$count'),
                    backgroundColor: green,
                    largeSize: 18,
                    offset: const Offset(4, -5),
                    child: const Icon(Icons.shopping_basket_outlined, size: 23),
                  ),
                ),
                if (!mobile) ...[
                  SizedBox(width: w >= 1250 ? 10 : 2),
                  AccountControls(small: w < 1250),
                ],
                SizedBox(width: mobile ? 6 : 10),
                FilledButton(
                  onPressed: () => showPrescription(context),
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.only(
                      left: narrow
                          ? 0
                          : mobile
                          ? 10
                          : 16,
                      right: narrow ? 0 : 5,
                    ),
                    backgroundColor: green,
                    minimumSize: Size(narrow ? 40 : 0, mobile ? 40 : 46),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!narrow) ...[
                        Text(
                          w < 1250 ? 'Upload Rx' : 'Upload Prescription',
                          style: type(mobile ? 12 : 14, color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                      ],
                      CircleAvatar(
                        radius: mobile ? 15 : 18,
                        backgroundColor: lime,
                        child: Icon(
                          Icons.post_add_rounded,
                          size: mobile ? 18 : 21,
                          color: ink,
                          semanticLabel: narrow ? 'Upload prescription' : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (mobile) ...[
            const Divider(height: 1, color: Color(0xffe0e8e5)),
            Row(
              children: [
                const SizedBox(width: 6),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Tap(
                        onTap: () => showCity(context),
                        child: SizedBox(
                          height: 42,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 17,
                                color: green,
                              ),
                              const SizedBox(width: 4),
                              Text(city, style: type(13, weight: 600)),
                              const Icon(Icons.expand_more_rounded, size: 15),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const AccountControls(small: true),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Search extends StatefulWidget {
  const _Search(this.catalog);
  final Catalog catalog;
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  final controller = TextEditingController();
  final focus = FocusNode();
  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Autocomplete<Product>(
      textEditingController: controller,
      focusNode: focus,
      displayStringForOption: (p) => p.name,
      optionsBuilder: (value) => value.text.trim().isEmpty
          ? const []
          : widget.catalog.search(value.text).take(5),
      onSelected: (product) {
        focus.unfocus();
        controller.clear();
        showProduct(context, product);
      },
      fieldViewBuilder: (context, controller, node, submit) => Container(
        height: 46,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [
            BoxShadow(
              color: Color(0x09003225),
              blurRadius: 16,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: TextField(
          controller: controller,
          focusNode: node,
          style: type(14),
          textInputAction: TextInputAction.search,
          onSubmitted: (v) => browse(context, query: v.trim()),
          onTapOutside: (_) => node.unfocus(),
          decoration: InputDecoration(
            hintText: 'Search for medicines, health products',
            hintStyle: type(14, color: muted),
            prefixIcon: const Icon(Icons.search_rounded, color: ink),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 13,
              horizontal: 12,
            ),
          ),
        ),
      ),
      optionsViewBuilder: (context, choose, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          elevation: 6,
          child: SizedBox(
            width: box.maxWidth,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                for (final product in options)
                  ListTile(
                    leading: Image.asset(product.photo, width: 36),
                    title: Text(product.name, style: type(15)),
                    onTap: () => choose(product),
                  ),
                ListTile(
                  title: Text(
                    'See all results',
                    style: type(15, color: green, weight: 700),
                  ),
                  trailing: const Icon(Icons.arrow_forward),
                  onTap: () =>
                      browse(this.context, query: controller.text.trim()),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
