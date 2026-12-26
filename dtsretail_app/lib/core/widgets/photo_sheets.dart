import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/theme/app_theme.dart';
import '../../shared/widgets/app_components.dart';

/// Lets the user choose between the camera and the stored photos.
Future<ImageSource?> showPhotoSourceSheet(BuildContext context, {required String title}) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final t = context.tokens;
      Widget option(ImageSource source, IconData icon, String label, String caption) => AppCard(
        onTap: () => Navigator.of(context).pop(source),
        child: Row(
          children: [
            _IconTile(icon: icon, tone: AppTone.info),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(caption, style: TextStyle(color: t.muted, fontSize: 12.5, height: 1.35)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: t.muted),
          ],
        ),
      );
      return _Sheet(
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          option(ImageSource.camera, Icons.photo_camera_outlined, 'Camera', 'Take a new picture'),
          const SizedBox(height: 10),
          option(
            ImageSource.gallery,
            Icons.photo_library_outlined,
            'Gallery',
            'Pick a stored picture. The app only sees the one you pick.',
          ),
        ],
      );
    },
  );
}

/// Explains why access is needed. True when the user taps [action].
Future<bool> showAccessSheet(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String action,
  AppTone tone = AppTone.info,
}) async {
  final accepted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _Sheet(
      children: [
        _IconTile(icon: icon, tone: tone),
        const SizedBox(height: 14),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(message, style: TextStyle(color: context.tokens.muted, fontSize: 14, height: 1.5)),
        const SizedBox(height: 20),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(action)),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Not now')),
        ),
      ],
    ),
  );
  return accepted ?? false;
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.tokens.border,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
            ),
            const SizedBox(height: 18),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.tone});

  final IconData icon;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadii.control)),
      child: Icon(icon, color: fg, size: 24),
    );
  }
}
