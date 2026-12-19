import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/forms.dart';
import '../core/store.dart';

const states = [
  'Andaman and Nicobar Islands',
  'Andhra Pradesh',
  'Arunachal Pradesh',
  'Assam',
  'Bihar',
  'Chandigarh',
  'Chhattisgarh',
  'Dadra and Nagar Haveli and Daman and Diu',
  'Delhi',
  'Goa',
  'Gujarat',
  'Haryana',
  'Himachal Pradesh',
  'Jammu and Kashmir',
  'Jharkhand',
  'Karnataka',
  'Kerala',
  'Ladakh',
  'Lakshadweep',
  'Madhya Pradesh',
  'Maharashtra',
  'Manipur',
  'Meghalaya',
  'Mizoram',
  'Nagaland',
  'Odisha',
  'Puducherry',
  'Punjab',
  'Rajasthan',
  'Sikkim',
  'Tamil Nadu',
  'Telangana',
  'Tripura',
  'Uttar Pradesh',
  'Uttarakhand',
  'West Bengal',
];

Future<Json?> editAddress(BuildContext context, {Json? address}) =>
    showDialog<Json>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AddressForm(address),
    );

class _AddressForm extends ConsumerStatefulWidget {
  const _AddressForm(this.address);
  final Json? address;
  @override
  ConsumerState<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends ConsumerState<_AddressForm> {
  final form = GlobalKey<FormState>();
  late final Json values;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    final user = ref.read(sessionProvider)!;
    values = {...?widget.address};
    values.remove('id');
    values['recipient'] ??= user['name'];
    values['city'] ??= ref.read(cityProvider);
    values['phone'] = ((values['phone'] ?? user['phone'] ?? '') as String)
        .replaceFirst(RegExp(r'^\+91'), '');
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    form.currentState!.save();
    final id = widget.address?['id'];
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final body = {...values};
      if (body['line2'] == '') body.remove('line2');
      final result = await ref
          .read(apiProvider)
          .request(
            id == null ? '/addresses' : '/addresses/$id',
            method: id == null ? 'POST' : 'PUT',
            body: body,
          );
      if (mounted) Navigator.pop(context, result['address']);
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
  Widget build(BuildContext context) {
    Widget input(
      String key,
      String label, {
      int? digits,
      String? hint,
    }) => TextFormField(
      initialValue: values[key],
      decoration: field(
        label,
        hint: hint,
      ).copyWith(prefixText: key == 'phone' ? '+91  ' : null),
      textInputAction: TextInputAction.next,
      keyboardType: digits == null ? TextInputType.text : TextInputType.number,
      inputFormatters: digits == null
          ? null
          : [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(digits),
            ],
      validator: (v) {
        final text = v?.trim() ?? '';
        if (key == 'phone' && !RegExp(r'^[6-9]\d{9}$').hasMatch(text)) {
          return 'Enter a 10-digit mobile number.';
        }
        if (key == 'postalCode' && !RegExp(r'^[1-9]\d{5}$').hasMatch(text)) {
          return 'Enter a valid PIN.';
        }
        if (key != 'line2' && text.isEmpty) return 'Required';
        if (key == 'recipient' && text.length < 2) {
          return 'Enter the recipient’s name.';
        }
        if (text.length > (key.startsWith('line') ? 160 : 80)) {
          return 'Please shorten this field.';
        }
        return null;
      },
      onSaved: (v) => values[key] = v?.trim(),
    );
    return FormPanel(
      title: widget.address == null
          ? 'Add delivery address'
          : 'Edit delivery address',
      subtitle: 'Delivery within India',
      width: 540,
      busy: busy,
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            input('recipient', 'Full name'),
            const SizedBox(height: 16),
            input('phone', 'Mobile number', digits: 10),
            const SizedBox(height: 16),
            input(
              'line1',
              'House, flat or building',
              hint: 'Flat 12, Lotus Apartments',
            ),
            const SizedBox(height: 16),
            input('line2', 'Street, area or landmark (optional)'),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: input('city', 'City or town')),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: input('postalCode', 'PIN code', digits: 6),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: states.contains(values['state'])
                  ? values['state']
                  : null,
              decoration: field('State or union territory'),
              isExpanded: true,
              items: [
                for (final state in states)
                  DropdownMenuItem(
                    value: state,
                    child: Text(state, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => values['state'] = v,
              validator: (v) =>
                  v == null ? 'Select a state or union territory.' : null,
            ),
            if (error != null) ...[
              const SizedBox(height: 14),
              Notice(error!, error: true),
            ],
            const SizedBox(height: 24),
            PrimaryAction(
              'Save address',
              save,
              icon: Icons.check_rounded,
              busy: busy,
            ),
          ],
        ),
      ),
    );
  }
}
