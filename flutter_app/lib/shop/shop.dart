import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../core/store.dart';
import '../core/ui.dart';
import '../home/navigation.dart';
import 'grid.dart';

class Shop extends StatefulWidget {
  const Shop(this.catalog, this.params, {super.key});
  final Catalog catalog;
  final Map<String, String> params;
  @override
  State<Shop> createState() => _ShopState();
}

class _ShopState extends State<Shop> {
  late final search = TextEditingController(text: widget.params['q']);
  late String? category = widget.params['category'];
  bool available = false;
  String sort = 'Featured';
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.catalog.search(
      search.text,
      category: category,
      available: available,
    );
    switch (sort) {
      case 'Price: low to high':
        products.sort((a, b) => a.price.compareTo(b.price));
      case 'Price: high to low':
        products.sort((a, b) => b.price.compareTo(a.price));
      case 'Name':
        products.sort((a, b) => a.name.compareTo(b.name));
    }
    return SingleChildScrollView(
      child: Column(
        children: [
          ColoredBox(
            color: green,
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 1440),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
                child: StoreHeader(catalog: widget.catalog),
              ),
            ),
          ),
          Container(
            constraints: const BoxConstraints(maxWidth: 1320),
            padding: const EdgeInsets.fromLTRB(18, 28, 18, 60),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go('/'),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Home'),
                ),
                const SizedBox(height: 12),
                Text('All products', style: type(36, weight: 700)),
                const SizedBox(height: 20),
                TextField(
                  controller: search,
                  autofocus: widget.params.containsKey('q'),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search products',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: snow,
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(search.clear),
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final c in [null, ...widget.catalog.categories])
                      ChoiceChip(
                        label: Text(c ?? 'All'),
                        selected: c == category,
                        onSelected: (_) => setState(() => category = c),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 16,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilterChip(
                      label: const Text('In stock'),
                      selected: available,
                      onSelected: (v) => setState(() => available = v),
                    ),
                    DropdownButton<String>(
                      value: sort,
                      items: [
                        for (final s in [
                          'Featured',
                          'Price: low to high',
                          'Price: high to low',
                          'Name',
                        ])
                          DropdownMenuItem(
                            value: s,
                            child: Text(s, style: type(15)),
                          ),
                      ],
                      onChanged: (v) => setState(() => sort = v!),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (products.isEmpty)
                  Center(
                    child: Column(
                      children: [
                        Text(
                          'No matching products',
                          style: type(21, weight: 700),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            category = null;
                            available = false;
                            search.clear();
                          }),
                          child: const Text('Reset filters'),
                        ),
                      ],
                    ),
                  )
                else
                  ProductGrid(products),
              ],
            ),
          ),
          Footer(widget.catalog.preview),
        ],
      ),
    );
  }
}
