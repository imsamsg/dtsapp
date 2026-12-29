import 'package:flutter/material.dart';
import '../services/camera_access.dart';

/// Close and light buttons over the camera preview.
class ScannerTopBar extends StatelessWidget {
  const ScannerTopBar({super.key, this.title = 'Scan barcode', required this.onClose, required this.torchOn, required this.onTorch});

  final String title;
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
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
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

/// For a barcode the camera cannot read or that is small or far, or a phone
/// with more cameras.
class ScannerBottomBar extends StatelessWidget {
  const ScannerBottomBar({
    super.key,
    required this.onType,
    required this.onSwitchCamera,
    this.onZoom,
    this.zoomedIn = false,
  });

  final VoidCallback onType;

  /// Null hides the button.
  final VoidCallback? onSwitchCamera;

  /// Null hides the button.
  final VoidCallback? onZoom;
  final bool zoomedIn;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String label, VoidCallback onPressed) => TextButton.icon(
      style: TextButton.styleFrom(
        backgroundColor: const Color(0x99000000),
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 20),
      label: Text(label),
      onPressed: onPressed,
    );
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          button(Icons.keyboard_outlined, 'Type code', onType),
          if (onZoom case final onZoom?)
            button(
              zoomedIn ? Icons.zoom_out_rounded : Icons.zoom_in_rounded,
              zoomedIn ? 'Zoom out' : 'Zoom in',
              onZoom,
            ),
          if (onSwitchCamera case final onSwitch?) button(Icons.cameraswitch_outlined, 'Flip camera', onSwitch),
        ],
      ),
    );
  }
}

/// Returns the typed barcode.
class TypeBarcodeDialog extends StatefulWidget {
  const TypeBarcodeDialog({super.key});

  @override
  State<TypeBarcodeDialog> createState() => _TypeBarcodeDialogState();
}

class _TypeBarcodeDialogState extends State<TypeBarcodeDialog> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _code.text.trim();
    if (code.isNotEmpty) Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Type barcode'),
    content: TextField(
      controller: _code,
      autofocus: true,
      keyboardType: TextInputType.visiblePassword,
      autocorrect: false,
      textInputAction: TextInputAction.done,
      decoration: const InputDecoration(hintText: 'Numbers under the barcode'),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
      TextButton(onPressed: _submit, child: const Text('Use barcode')),
    ],
  );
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
                    ? 'To scan, ${CameraAccess.steps}'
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
