import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:medcare/core/store.dart';
import 'package:medcare/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product product(int image, int stock, String name, String category) =>
    Product.fromJson({
      'sku': 'sample$image',
      'name': name,
      'category': category,
      'stock': stock,
      'price': 249,
      'mrp': 349,
      'image': image,
      'pack': '100 tablets',
    });

final vitamin = product(2, 2, 'Vitamin C 500 mg', 'Supplements');
final catalog = Catalog([
  vitamin,
  product(8, 0, 'Cough Syrup', 'Syrups'),
], true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final fonts = FontLoader('DM Sans')
      ..addFont(rootBundle.load('assets/DMSans.ttf'));
    await fonts.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('filters combine search terms, category and stock', () {
    expect(catalog.search('500 VITAMIN'), [vitamin]);
    expect(catalog.search('syrup', available: true), isEmpty);
    expect(catalog.search('vitamin', category: 'Syrups'), isEmpty);
  });

  test('basket persists, respects stock and removes empty lines', () async {
    final prefs = await SharedPreferences.getInstance();
    ProviderContainer create() =>
        ProviderContainer(overrides: [preferences.overrideWithValue(prefs)]);
    final store = create();
    final basket = store.read(basketProvider.notifier);
    basket.set(vitamin, 2);
    basket.set(vitamin, 3);
    basket.set(catalog.products.last, 1);
    expect(store.read(basketProvider), {'sample2': 2});
    store.dispose();
    final next = create();
    expect(next.read(basketProvider), {'sample2': 2});
    next.read(basketProvider.notifier).set(vitamin, 0);
    expect(next.read(basketProvider), isEmpty);
    next.dispose();
  });

  Future<void> mount(WidgetTester tester) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferences.overrideWithValue(prefs),
          catalogProvider.overrideWith((ref) async => catalog),
        ],
        child: const MedCare(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('account actions switch forms and validate before submitting', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 850);
    addTearDown(tester.view.reset);
    await mount(tester);
    await tester.tap(find.text('Sign up'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
    await tester.tap(find.text('Sign up').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter your full name.'), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    await tester.tap(find.text('Already registered? Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home and catalog fit phone through desktop widths', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await mount(tester);
    for (final width in [
      320,
      360,
      378,
      390,
      410,
      540,
      759,
      760,
      820,
      1049,
      1050,
      1150,
      1230,
      1250,
      1440,
    ]) {
      tester.view.physicalSize = Size(width.toDouble(), 900);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'home at $width');
      expect(find.text('Shop Now'), findsOneWidget);
      expect(find.byIcon(Icons.login_rounded), findsOneWidget);
      expect(find.byIcon(Icons.person_add_alt_1_rounded), findsOneWidget);
      expect(find.text('Login'), findsOneWidget);
      expect(find.text('Sign up'), findsOneWidget);
    }
    await tester.tap(find.text('Shop Now'));
    await tester.pumpAndSettle();
    expect(find.text('All products'), findsOneWidget);
    for (final width in [320, 378, 390, 760, 1050, 1280]) {
      tester.view.physicalSize = Size(width.toDouble(), 900);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'catalog at $width');
    }
    await tester.enterText(find.byType(TextField).last, 'nothing');
    await tester.pumpAndSettle();
    expect(find.text('No matching products'), findsOneWidget);
    await tester.tap(find.text('Reset filters'));
    await tester.pumpAndSettle();
    expect(find.text('Add to cart'), findsOneWidget);
    await tester.tap(find.text('Add to cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Shopping cart'));
    await tester.pumpAndSettle();
    expect(find.text('Subtotal'), findsOneWidget);
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(
      find.text('Sign in or create an account to continue to delivery.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Increase quantity').last);
    await tester.pumpAndSettle();
    expect(find.text('₹498'), findsWidgets);
    await tester.tap(find.byTooltip('Remove Vitamin C 500 mg'));
    await tester.pumpAndSettle();
    expect(find.text('Your cart is empty'), findsOneWidget);
  });
}
