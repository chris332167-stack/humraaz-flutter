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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: Palette.emerald, borderRadius: BorderRadius.circular(14)),
        child: Image.asset(
          'assets/images/humraaz_logo.png',
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Center(child: Text('Humraaz', style: TextStyle(color: Palette.ivory, fontWeight: FontWeight.w800, fontSize: 20))),
        ),
      );
}
