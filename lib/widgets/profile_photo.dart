import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../core/theme.dart';

class ProfilePhoto extends StatelessWidget {
  final String imageUrl;
  final bool blurred;
  final BoxFit fit;

  const ProfilePhoto({super.key, required this.imageUrl, required this.blurred, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          imageUrl.isEmpty
              ? Container(color: Palette.sage, child: const Icon(Icons.person, size: 70, color: Palette.emerald))
              : ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: blurred ? 18 : 0, sigmaY: blurred ? 18 : 0),
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: fit,
                    placeholder: (_, __) => Container(color: Palette.sage),
                    errorWidget: (_, __, ___) => Container(color: Palette.sage, child: const Icon(Icons.person, size: 70, color: Palette.emerald)),
                  ),
                ),
          if (blurred)
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: .48), borderRadius: BorderRadius.circular(18)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.lock_outline, size: 13, color: Colors.white),
                  SizedBox(width: 5),
                  Text('Private photos', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
        ],
      );
}
