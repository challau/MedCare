import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../core/ui.dart';
import '../core/store.dart';
import '../shop/dialogs.dart';
import 'navigation.dart';

class StoreHero extends StatelessWidget {
  const StoreHero({super.key, required this.catalog, required this.explore});
  final Catalog catalog;
  final VoidCallback explore;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: green,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1440),
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final mobile = w < 760;
            final phoneScale = (w / 410).clamp(.8, 1.15);
            final scale = mobile ? phoneScale : w / 1240;
            final inset = mobile ? w * .043 : w * .045;
            final photo = mobile ? math.min(w * .84, 448.0) : w * .518;
            final height = mobile ? 146 + 278 * scale + photo : 104 + w * .531;
            final title = mobile ? 41 * scale : w * .0505;
            final featured =
                catalog.products.where((p) => p.image == 2).firstOrNull ??
                catalog.products.firstOrNull;
            return SizedBox(
              height: height,
              child: Stack(
                children: [
                  Positioned(
                    left: mobile ? inset : inset * .74,
                    bottom: mobile ? photo * .22 : -w * .078,
                    width: mobile ? w * 2.3 : w - inset * 1.48,
                    child: ExcludeSemantics(
                      child: FittedBox(
                        fit: BoxFit.fitWidth,
                        child: Text(
                          'PHARMACY',
                          style: type(
                            160,
                            color: Colors.white.withValues(alpha: .15),
                            height: 1,
                            weight: 900,
                            spacing: -5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: mobile ? -photo * .095 : w * .026,
                    bottom: 0,
                    height: photo,
                    width: photo,
                    child: Image.asset(
                      'assets/doctor.webp',
                      semanticLabel: 'Smiling doctor holding a vitamin bottle',
                      fit: BoxFit.contain,
                    ),
                  ),
                  Positioned(
                    top: mobile ? 16 : 24,
                    left: mobile ? inset : w * .033,
                    right: mobile ? inset : w * .033,
                    child: StoreHeader(catalog: catalog),
                  ),
                  Positioned(
                    left: inset,
                    top: mobile ? 150 : 100 + w * .067,
                    width: mobile ? w - 2 * inset : w * .441,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'Your Trusted\nOnline Pharmacy\nfor Every Need',
                            style: type(
                              title,
                              color: Colors.white,
                              weight: 650,
                              height: 1.065,
                              spacing: -title * .016,
                            ),
                          ),
                        ),
                        SizedBox(height: mobile ? 15 : 18 * scale),
                        Text(
                          'Find medicines, everyday essentials and\nhealthcare products in one place.',
                          style: type(
                            mobile ? 14.6 * scale : math.max(14, 18 * scale),
                            color: Colors.white,
                            height: 1.5,
                            weight: 400,
                            spacing: -.22,
                          ),
                        ),
                        SizedBox(height: (mobile ? 23 : 31) * scale),
                        Row(
                          children: [
                            _Action(
                              'Shop Now',
                              () => context.go('/shop'),
                              mobile: mobile,
                              scale: scale,
                              primary: true,
                            ),
                            SizedBox(width: 14 * scale),
                            _Action(
                              'Explore More',
                              explore,
                              mobile: mobile,
                              scale: scale,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (catalog.preview)
                    Positioned(
                      left: inset,
                      bottom: mobile ? photo * .77 : w * .109,
                      child: _Rating(mobile ? phoneScale * .73 : scale),
                    ),
                  if (featured != null)
                    Positioned(
                      bottom: mobile ? 16 : 25 * scale,
                      left: mobile ? inset : null,
                      right: mobile ? null : w * .052,
                      child: _Featured(
                        featured,
                        mobile ? phoneScale * .63 : scale,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action(
    this.text,
    this.onTap, {
    required this.mobile,
    required this.scale,
    this.primary = false,
  });
  final String text;
  final VoidCallback onTap;
  final bool mobile, primary;
  final double scale;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: (primary ? 146 : 172) * scale * (mobile ? .81 : 1),
    height: math.max(44, (mobile ? 44 : 53) * scale),
    child: TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        backgroundColor: primary ? lime : Colors.transparent,
        side: primary ? null : const BorderSide(color: Colors.white, width: 1),
        foregroundColor: primary ? ink : Colors.white,
        shape: const StadiumBorder(),
      ),
      child: Text(
        text,
        style: type(
          math.max(13, (mobile ? 15 : 18) * scale),
          color: primary ? ink : Colors.white,
          weight: primary ? 700 : 600,
        ),
      ),
    ),
  );
}

class _Rating extends StatelessWidget {
  const _Rating(this.s);
  final double s;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 132 * s,
        height: 48 * s,
        child: Stack(
          children: [
            for (int i = 0; i < 3; i++)
              Positioned(
                left: i * 37 * s,
                child: Container(
                  width: 48 * s,
                  height: 48 * s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                    image: DecorationImage(
                      image: AssetImage('assets/avatar$i.webp'),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.star_rounded,
                color: const Color(0xffffd335),
                size: 21 * s,
              ),
              Text(
                ' 4.9/5',
                style: type(16 * s, color: Colors.white, weight: 600),
              ),
            ],
          ),
          SizedBox(height: 3 * s),
          Text(
            'Rated by 2,400+ families',
            style: type(15 * s, color: Colors.white),
          ),
        ],
      ),
    ],
  );
}

class _Featured extends StatelessWidget {
  const _Featured(this.product, this.s);
  final Product product;
  final double s;
  @override
  Widget build(BuildContext context) => Container(
    width: 272 * s,
    height: 140 * s,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17 * s),
      boxShadow: const [
        BoxShadow(
          color: Color(0x24001710),
          blurRadius: 26,
          offset: Offset(0, 10),
        ),
      ],
    ),
    child: Tap(
      onTap: () => showProduct(context, product),
      child: Stack(
        children: [
          Positioned(
            left: 11 * s,
            top: 11 * s,
            bottom: 11 * s,
            width: 119 * s,
            child: PictureBox(
              product,
              padding: .09,
              color: const Color(0xffeff1ef),
            ),
          ),
          Positioned(
            top: 8 * s,
            right: 8 * s,
            child: CircleAvatar(
              radius: 19 * s,
              backgroundColor: lime,
              child: Icon(Icons.north_east_rounded, size: 20 * s, color: ink),
            ),
          ),
          Positioned(
            left: 144 * s,
            bottom: 14 * s,
            right: 10 * s,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 14 * s,
                  height: 14 * s,
                  padding: EdgeInsets.all(2 * s),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: green),
                  ),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: lime,
                    ),
                  ),
                ),
                SizedBox(height: 7 * s),
                Text(
                  product.name.replaceFirst(" 500 mg", "\n500 mg"),
                  style: type(17 * s, weight: 700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(product.pack, style: type(14 * s, color: muted)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
