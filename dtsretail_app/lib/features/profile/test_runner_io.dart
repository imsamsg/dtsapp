import 'dart:io';

/// True under `flutter test`, which sets FLUTTER_TEST.
final bool runningUnderFlutterTest = Platform.environment.containsKey('FLUTTER_TEST');
