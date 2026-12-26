import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import '../../shared/widgets/app_components.dart';
import '../widgets/photo_sheets.dart';
import 'camera_access.dart';

typedef PickedPhoto = ({List<int> bytes, String name});

/// Opens the camera or the stored photos, scaled so the longest side is at
/// most [maxSide]. Returns null when there is no photo to use.
typedef PhotoPicker =
    Future<PickedPhoto?> Function(
      BuildContext context,
      ImageSource source, {
      required double maxSide,
      required int quality,
    });

/// Opens the phone's camera or photo picker and returns the chosen file.
typedef PhotoLauncher = Future<XFile?> Function(ImageSource source, {required double maxSide, required int quality});

final photoLauncherProvider = Provider<PhotoLauncher>((ref) {
  final platform = ImagePickerPlatform.instance;
  // The system photo picker shares only the photos the user taps, so it needs
  // no permission to the rest of the gallery.
  if (platform is ImagePickerAndroid) platform.useAndroidPhotoPicker = true;
  return (source, {required maxSide, required quality}) =>
      ImagePicker().pickImage(source: source, maxWidth: maxSide, maxHeight: maxSide, imageQuality: quality);
});

final photoPickerProvider = Provider<PhotoPicker>((ref) {
  final access = ref.watch(cameraAccessProvider);
  final launch = ref.watch(photoLauncherProvider);
  return (context, source, {required maxSide, required quality}) async {
    if (source == ImageSource.camera && !await access.isGranted()) {
      if (!context.mounted) return null;
      final proceed = await showAccessSheet(
        context,
        icon: Icons.photo_camera_outlined,
        title: 'Allow camera access',
        message: 'The camera is used to take pictures and scan barcodes. Your phone will ask you to allow it next.',
        action: 'Continue',
      );
      if (!proceed) return null;
    }
    try {
      final file = await launch(source, maxSide: maxSide, quality: quality);
      return file == null ? null : (bytes: await file.readAsBytes(), name: file.name);
    } on PlatformException catch (error) {
      if (error.code != 'camera_access_denied') rethrow;
      if (!context.mounted) return null;
      final open = await showAccessSheet(
        context,
        icon: Icons.no_photography_outlined,
        tone: AppTone.warning,
        title: 'Camera access is off',
        message: 'To take a picture, open settings, tap Permissions, then Camera, and choose Allow.',
        action: 'Open settings',
      );
      if (open) await access.openSettings();
      return null;
    }
  };
});
