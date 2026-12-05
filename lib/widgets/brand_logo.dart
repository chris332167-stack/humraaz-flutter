import 'package:flutter/material.dart';
import '../core/theme.dart';

class BrandLogo extends StatelessWidget {
  final double width;
  final double height;
  const BrandLogo({super.key, required this.width, required this.height});

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: Palette.emerald, borderRadius: BorderRadius.circular(16)),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.auto_awesome, color: Palette.gold, size: 25),
          const SizedBox(width: 9),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('Humraaz', style: TextStyle(color: Palette.ivory, fontWeight: FontWeight.w800, fontSize: height * .43, letterSpacing: -.2)))),
        ]),
      );
}
