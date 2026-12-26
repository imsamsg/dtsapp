import 'package:dtsretail_app/core/services/camera_access.dart';
import 'package:dtsretail_app/core/services/photo_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

class _Access implements CameraAccess {
  _Access({required this.granted});
  final bool granted;
  int settingsOpened = 0;

  @override
  Future<bool> isGranted() async => granted;

  @override
  Future<void> openSettings() async => settingsOpened++;
}

void main() {
  Future<List<ImageSource>> open(WidgetTester tester, _Access access, ImageSource source, {bool refuse = false}) async {
    final launched = <ImageSource>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cameraAccessProvider.overrideWithValue(access),
          photoLauncherProvider.overrideWithValue((source, {required maxSide, required quality}) async {
            launched.add(source);
            if (refuse) throw PlatformException(code: 'camera_access_denied');
            return null;
          }),
        ],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => ref.read(photoPickerProvider)(context, source, maxSide: 100, quality: 80),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    return launched;
  }

  testWidgets('explains the camera first, and stops on Not now', (tester) async {
    final launched = await open(tester, _Access(granted: false), ImageSource.camera);
    expect(find.text('Allow camera access'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(launched, isEmpty);
  });

  testWidgets('offers settings after the camera is refused', (tester) async {
    final access = _Access(granted: false);
    final launched = await open(tester, access, ImageSource.camera, refuse: true);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(launched, [ImageSource.camera]);
    expect(find.text('Camera access is off'), findsOneWidget);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(access.settingsOpened, 1);
  });

  testWidgets('goes straight to the camera once allowed, and to the gallery always', (tester) async {
    expect(await open(tester, _Access(granted: true), ImageSource.camera), [ImageSource.camera]);
    await tester.pumpWidget(const SizedBox());
    expect(await open(tester, _Access(granted: false), ImageSource.gallery), [ImageSource.gallery]);
  });
}
