import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';

class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.imageUrl,
    required this.heroTag,
    this.borderRadius = 12,
    this.fallbackIconSize = 28,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
  });

  final String? imageUrl;
  final String heroTag;
  final double borderRadius;
  final double fallbackIconSize;
  final BoxFit fit;

  /// The part that stays in view when [fit] crops.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: heroTag,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: (imageUrl == null || imageUrl!.isEmpty) ? _fallback(context) : _networkImage(context, imageUrl!),
      ),
    );
  }

  Widget _networkImage(BuildContext context, String url) {
    return Image.network(
      url,
      fit: fit,
      alignment: alignment,
      width: double.infinity,
      height: double.infinity,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          child: child,
        );
      },
      errorBuilder: (context, error, stackTrace) => _fallback(context),
    );
  }

  Widget _fallback(BuildContext context) {
    final t = context.tokens;
    return Container(
      color: t.bg,
      alignment: Alignment.center,
      child: Icon(Icons.inventory_2_outlined, size: fallbackIconSize, color: t.muted),
    );
  }
}
