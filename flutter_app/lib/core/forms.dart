import 'package:material_ui/material_ui.dart';

import 'ui.dart';

class FormPanel extends StatelessWidget {
  const FormPanel({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.width = 460,
    this.busy = false,
    this.brand = false,
  });
  final String title;
  final String? subtitle;
  final Widget child;
  final double width;
  final bool busy, brand;
  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.sizeOf(context).width < 500 ? 18.0 : 28.0;
    return PopScope(
      canPop: !busy,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: Colors.white,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: brand
                          ? const Mark(size: 21)
                          : Text(title, style: type(25, weight: 700)),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: busy ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                      style: IconButton.styleFrom(backgroundColor: snow),
                    ),
                  ],
                ),
                if (brand) ...[
                  const SizedBox(height: 20),
                  Text(title, style: type(29, weight: 700)),
                ],
                if (subtitle != null) ...[
                  const SizedBox(height: 6),
                  Text(subtitle!, style: type(15, color: muted, height: 1.4)),
                ],
                const SizedBox(height: 22),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

InputDecoration field(
  String label, {
  IconData? icon,
  Widget? suffix,
  String? helper,
  String? hint,
}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color),
  );
  return InputDecoration(
    labelText: label,
    labelStyle: type(15, color: muted),
    hintText: hint,
    helperText: helper,
    helperMaxLines: 3,
    errorMaxLines: 3,
    prefixIcon: icon == null ? null : Icon(icon, size: 21, color: muted),
    suffixIcon: suffix,
    enabledBorder: border(const Color(0xffced9d5)),
    focusedBorder: border(green),
    errorBorder: border(Colors.red),
    border: border(green),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
  );
}

class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.error = false});
  final String text;
  final bool error;
  @override
  Widget build(BuildContext context) {
    final color = error ? const Color(0xffa23124) : green;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            error ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(text, style: type(14, color: color, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

class PrimaryAction extends StatelessWidget {
  const PrimaryAction(
    this.text,
    this.onTap, {
    super.key,
    this.icon = Icons.arrow_forward_rounded,
    this.busy = false,
  });
  final String text;
  final VoidCallback? onTap;
  final IconData icon;
  final bool busy;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onTap,
    style: FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    ),
    child: busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(text, textAlign: TextAlign.center)),
              const SizedBox(width: 9),
              Icon(icon, size: 20),
            ],
          ),
  );
}
