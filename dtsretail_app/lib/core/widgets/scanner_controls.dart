import 'package:flutter/material.dart';

/// Close and light buttons over the camera preview.
class ScannerTopBar extends StatelessWidget {
  const ScannerTopBar({super.key, required this.onClose, required this.torchOn, required this.onTorch});

  final VoidCallback onClose;
  final bool torchOn;

  /// Null hides the light button, for phones without one.
  final VoidCallback? onTorch;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String tooltip, VoidCallback onPressed, {bool active = false}) => IconButton(
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: active ? Colors.white : const Color(0x73000000),
        foregroundColor: active ? Colors.black : Colors.white,
        fixedSize: const Size(48, 48),
      ),
      icon: Icon(icon),
      onPressed: onPressed,
    );
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          button(Icons.close_rounded, 'Close scanner', onClose),
          const Expanded(
            child: Text(
              'Scan barcode',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          if (onTorch case final toggle?)
            button(
              torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              torchOn ? 'Turn light off' : 'Turn light on',
              toggle,
              active: torchOn,
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}

/// Shown instead of the preview when the camera cannot be used.
class ScannerProblem extends StatelessWidget {
  const ScannerProblem({super.key, required this.accessDenied, required this.onOpenSettings});

  final bool accessDenied;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              const Icon(Icons.no_photography_outlined, color: Colors.white, size: 52),
              const SizedBox(height: 18),
              Text(
                accessDenied ? 'Camera access is off' : 'The camera could not start',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                accessDenied
                    ? 'To scan, open settings, tap Permissions, then Camera, and choose Allow.'
                    : 'Close the scanner and try again.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.5),
              ),
              if (accessDenied) ...[
                const SizedBox(height: 22),
                FilledButton(onPressed: onOpenSettings, child: const Text('Open settings')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
