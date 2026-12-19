import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/store.dart';
import 'core/ui.dart';
import 'home/home.dart';
import 'shop/shop.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [preferences.overrideWithValue(storage)],
      child: const MedCare(),
    ),
  );
}

final router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (_, _) => const StorePage()),
    GoRoute(
      path: '/shop',
      builder: (_, state) => StorePage(
        key: ValueKey(state.uri),
        params: state.uri.queryParameters,
      ),
    ),
  ],
);

class MedCare extends StatelessWidget {
  const MedCare({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'MedCare | Online Pharmacy',
    debugShowCheckedModeBanner: false,
    routerConfig: router,
    theme: ThemeData(
      fontFamily: 'DM Sans',
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        primary: green,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: Colors.white,
      iconTheme: const IconThemeData(color: ink),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(44, 46),
          textStyle: type(15, weight: 700),
        ),
      ),
    ),
  );
}

class StorePage extends ConsumerWidget {
  const StorePage({super.key, this.params});
  final Map<String, String>? params;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: ref
          .watch(catalogProvider)
          .when(
            data: (catalog) =>
                params == null ? Home(catalog) : Shop(catalog, params!),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Mark(),
                  const SizedBox(height: 22),
                  Text('Unable to load the catalog.', style: type(18)),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => ref.invalidate(catalogProvider),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
    ),
  );
}
