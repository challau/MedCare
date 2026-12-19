import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/ui.dart';
import '../checkout/addresses.dart';
import '../checkout/orders.dart';
import 'auth_dialog.dart';

class AccountControls extends ConsumerWidget {
  const AccountControls({super.key, this.small = false});
  final bool small;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider);
    if (user != null) {
      return PopupMenuButton<String>(
        tooltip: 'My account',
        position: PopupMenuPosition.under,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onSelected: (value) async {
          if (value == 'addresses') {
            showAddresses(context);
          }
          if (value == 'orders') {
            showOrders(context);
          }
          if (value == 'logout') {
            try {
              await ref.read(sessionProvider.notifier).logout();
            } on ApiProblem catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(e.message)));
              }
            }
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            enabled: false,
            height: 60,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user['name'],
                  style: type(16, weight: 700),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  user['email'],
                  style: type(13, color: muted),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const PopupMenuDivider(),
          for (final row in [
            ('addresses', 'My addresses', Icons.location_on_outlined),
            ('orders', 'My orders', Icons.shopping_bag_outlined),
            ('logout', 'Log out', Icons.logout_rounded),
          ])
            PopupMenuItem(
              value: row.$1,
              child: Row(
                children: [
                  Icon(row.$3, color: green, size: 21),
                  const SizedBox(width: 12),
                  Text(row.$2),
                ],
              ),
            ),
        ],
        child: SizedBox(
          height: 42,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.account_circle_outlined, color: green),
              const SizedBox(width: 6),
              Text(
                'My account',
                style: type(small ? 13 : 14, weight: 700, color: green),
              ),
              const Icon(Icons.expand_more_rounded, size: 18, color: green),
            ],
          ),
        ),
      );
    }
    Widget action(bool register) => TextButton.icon(
      style: TextButton.styleFrom(
        padding: EdgeInsets.symmetric(horizontal: small ? 6 : 10),
        minimumSize: const Size(0, 42),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: () => showAuth(context, register: register),
      icon: Icon(
        register ? Icons.person_add_alt_1_rounded : Icons.login_rounded,
        size: small ? 18 : 20,
        color: green,
      ),
      label: Text(
        register ? 'Sign up' : 'Login',
        style: type(small ? 13 : 14, color: green, weight: 700),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        action(false),
        Container(width: 1, height: 17, color: const Color(0xffc9d6d2)),
        action(true),
      ],
    );
  }
}
