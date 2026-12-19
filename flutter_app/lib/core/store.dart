import 'api.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Product {
  Product.fromJson(Map<String, dynamic> json)
    : sku = json['sku'],
      name = json['name'],
      category = json['category'],
      pack = json['pack'],
      price = json['price'],
      mrp = json['mrp'],
      stock = json['stock'],
      image = json['image'];

  final String sku, name, category, pack;
  final int price, mrp, stock, image;
  String get photo => 'assets/product$image.webp';
}

class Catalog {
  Catalog(this.products, this.preview);
  final List<Product> products;
  final bool preview;
  List<String> get categories =>
      products.map((p) => p.category).toSet().toList();

  List<Product> search(
    String query, {
    String? category,
    bool available = false,
  }) {
    final words = query.toLowerCase().trim().split(RegExp(r'\s+'));
    return products.where((p) {
      if (category != null && category != p.category) return false;
      if (available && p.stock < 1) return false;
      final value = '${p.name} ${p.category} ${p.pack}'.toLowerCase();
      return words.every(value.contains);
    }).toList();
  }
}

final catalogProvider = FutureProvider<Catalog>((ref) async {
  final json = await ref.watch(apiProvider).request('/catalog');
  return Catalog(
    (json['products'] as List).map((p) => Product.fromJson(p)).toList(),
    json['preview'] == true,
  );
});

final preferences = Provider<SharedPreferences>(
  (_) => throw StateError('Missing preferences'),
);

class Basket extends Notifier<Map<String, int>> {
  late String _key;
  @override
  Map<String, int> build() {
    final prefs = ref.watch(preferences);
    final user = ref.watch(sessionProvider);
    _key = user == null ? 'basket' : 'basket-${user['id']}';
    final entries = [...?prefs.getStringList(_key)];
    if (user != null && prefs.containsKey('basket')) {
      entries.addAll(prefs.getStringList('basket') ?? []);
      prefs.setStringList(_key, entries);
      prefs.remove('basket');
    }
    return {
      for (final item in entries)
        item.split(':').first: int.tryParse(item.split(':').last) ?? 0,
    };
  }

  void clear() {
    state = {};
    ref.read(preferences).remove(_key);
  }

  void set(Product product, int count) {
    if (count < 0 || count > product.stock) return;
    final updated = {...state};
    if (count == 0) {
      updated.remove(product.sku);
    } else {
      updated[product.sku] = count;
    }
    state = updated;
    ref
        .read(preferences)
        .setStringList(
          _key,
          updated.entries.map((e) => '${e.key}:${e.value}').toList(),
        );
  }
}

final basketProvider = NotifierProvider<Basket, Map<String, int>>(Basket.new);

class City extends Notifier<String> {
  @override
  String build() => ref.watch(preferences).getString('city') ?? 'Bengaluru';
  void select(String city) {
    state = city;
    ref.read(preferences).setString('city', city);
  }
}

final cityProvider = NotifierProvider<City, String>(City.new);
