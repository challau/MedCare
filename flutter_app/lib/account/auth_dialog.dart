import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/forms.dart';
import '../core/ui.dart';

Future<bool> showAuth(
  BuildContext context, {
  bool register = false,
  bool checkout = false,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _Auth(register, checkout),
    ) ??
    false;

class _Auth extends ConsumerStatefulWidget {
  const _Auth(this.register, this.checkout);
  final bool register, checkout;
  @override
  ConsumerState<_Auth> createState() => _AuthState();
}

class _AuthState extends ConsumerState<_Auth> {
  late bool registering = widget.register;
  bool busy = false, visible = false;
  String? error;
  var form = GlobalKey<FormState>();
  final name = TextEditingController(),
      email = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController();

  @override
  void dispose() {
    for (final c in [name, email, password, confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).authenticate({
        if (registering) 'name': name.text.trim(),
        'email': email.text.trim(),
        'password': password.text,
      }, register: registering);
      if (mounted) Navigator.pop(context, true);
    } on ApiProblem catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => FormPanel(
    brand: true,
    busy: busy,
    title: registering ? 'Create your account' : 'Welcome back',
    subtitle: widget.checkout
        ? 'Sign in or create an account to continue to delivery.'
        : registering
        ? 'Save delivery addresses and track your orders.'
        : 'Log in to see your addresses and orders.',
    child: Form(
      key: form,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (registering) ...[
              TextFormField(
                controller: name,
                decoration: field('Full name', icon: Icons.person_outline),
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                validator: (v) =>
                    v!.trim().length < 2 ? 'Enter your full name.' : null,
              ),
              const SizedBox(height: 18),
            ],
            TextFormField(
              controller: email,
              decoration: field(
                'Email address',
                icon: Icons.alternate_email_rounded,
              ),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              autocorrect: false,
              textInputAction: TextInputAction.next,
              validator: (v) =>
                  RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v!.trim())
                  ? null
                  : 'Enter a valid email address.',
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: password,
              obscureText: !visible,
              enableSuggestions: false,
              autocorrect: false,
              decoration: field(
                'Password',
                icon: Icons.lock_outline_rounded,
                helper: registering
                    ? 'At least 15 characters, up to 72 UTF-8 bytes.'
                    : null,
                suffix: IconButton(
                  tooltip: visible ? 'Hide password' : 'Show password',
                  onPressed: () => setState(() => visible = !visible),
                  icon: Icon(
                    visible
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                  ),
                ),
              ),
              autofillHints: [
                registering
                    ? AutofillHints.newPassword
                    : AutofillHints.password,
              ],
              textInputAction: registering
                  ? TextInputAction.next
                  : TextInputAction.done,
              onFieldSubmitted: (_) {
                if (!registering) submit();
              },
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Enter your password.';
                }
                if (registering && v.runes.length < 15) {
                  return 'Use at least 15 characters.';
                }
                return utf8.encode(v).length > 72
                    ? 'Password exceeds 72 bytes.'
                    : null;
              },
            ),
            if (registering) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: confirm,
                obscureText: !visible,
                enableSuggestions: false,
                autocorrect: false,
                decoration: field(
                  'Confirm password',
                  icon: Icons.lock_outline_rounded,
                ),
                onFieldSubmitted: (_) => submit(),
                validator: (v) =>
                    v != password.text ? 'Passwords must match.' : null,
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 16),
              Notice(error!, error: true),
            ],
            const SizedBox(height: 22),
            PrimaryAction(
              registering ? 'Sign up' : 'Login',
              submit,
              busy: busy,
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      registering = !registering;
                      error = null;
                      visible = false;
                      password.clear();
                      confirm.clear();
                      form = GlobalKey<FormState>();
                    }),
              child: Text(
                registering
                    ? 'Already registered? Log in'
                    : 'New to MedCare? Sign up',
                textAlign: TextAlign.center,
                style: type(14, weight: 700, color: green),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
