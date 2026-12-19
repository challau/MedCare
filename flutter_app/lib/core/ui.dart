import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'store.dart';

const green = Color(0xff006752);
const lime = Color(0xffe4fc36);
const ink = Color(0xff10241c);
const muted = Color(0xff53645e);
const snow = Color(0xfff6f8f7);

TextStyle type(
  double size, {
  Color color = ink,
  int weight = 500,
  double height = 1.25,
  double? spacing,
}) => TextStyle(
  fontFamily: 'DM Sans',
  fontSize: size,
  color: color,
  height: height,
  fontWeight: FontWeight.values[(weight ~/ 100) - 1],
  fontVariations: [
    FontVariation('wght', weight.toDouble()),
    FontVariation('opsz', size.clamp(14, 32).toDouble()),
  ],
  letterSpacing: spacing ?? -size * .012,
);

class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 24});
  final double size;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SvgPicture.asset(
        'assets/mark.svg',
        width: size * 1.55,
        height: size * 1.55,
      ),
      SizedBox(width: size * .42),
      Text(
        'MedCare',
        style: type(
          size,
          weight: 800,
          spacing: -size * .025,
          color: const Color(0xff003e32),
        ),
      ),
    ],
  );
}

class Tap extends StatelessWidget {
  const Tap({
    super.key,
    required this.child,
    required this.onTap,
    this.radius = 14,
    this.label,
  });
  final Widget child;
  final VoidCallback onTap;
  final double radius;
  final String? label;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: onTap,
        child: child,
      ),
    ),
  );
}

class PictureBox extends StatelessWidget {
  const PictureBox(
    this.product, {
    super.key,
    this.padding = 0.12,
    this.color = const Color(0xfff8f9f8),
  });
  final Product product;
  final double padding;
  final Color color;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Center(
      child: FractionallySizedBox(
        heightFactor: 1 - 2 * padding,
        widthFactor: 1 - 2 * padding,
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(color, BlendMode.modulate),
          child: Image.asset(
            product.photo,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
        ),
      ),
    ),
  );
}
