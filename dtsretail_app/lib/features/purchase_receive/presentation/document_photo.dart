import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/photo_picker.dart';
import '../../../core/widgets/photo_sheets.dart';

typedef DocumentPhoto = PickedPhoto;

/// Asks for camera or gallery and returns a photo sized for upload.
final documentPhotoProvider = Provider<Future<DocumentPhoto?> Function(BuildContext)>((ref) {
  final pick = ref.watch(photoPickerProvider);
  return (context) async {
    final source = await showPhotoSourceSheet(context, title: 'Add the document');
    if (source == null || !context.mounted) return null;
    return pick(context, source, maxSide: 1800, quality: 70);
  };
});
