import 'package:flutter/material.dart';

/// Shows a picture full screen, with pinch to zoom.
Future<void> showProductImage(BuildContext context, ImageProvider image) {
  return showDialog<void>(
    context: context,
    useSafeArea: false,
    barrierColor: Colors.black,
    builder: (context) => Stack(
      children: [
        Positioned.fill(
          child: InteractiveViewer(
            maxScale: 5,
            child: Image(
              image: image,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) =>
                  const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 56)),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: SafeArea(
            minimum: const EdgeInsets.all(12),
            child: IconButton.filled(
              tooltip: 'Close picture',
              style: IconButton.styleFrom(backgroundColor: Colors.white24, foregroundColor: Colors.white),
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ],
    ),
  );
}
