import 'dart:async';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../../core/api/dio_client.dart';
import '../../../../core/services/push_messaging.dart';
import '../../data/notification_repository.dart';

/// Tells the server which phone gets the signed-in user's pushes. Failures stay
/// silent: the inbox works without push, and [resume] tries again.
class PushRegistration {
  PushRegistration(this._push, this._repository);

  static const _signOutLimit = Duration(seconds: 5);

  final PushMessaging _push;
  final NotificationRepository _repository;

  late final Future<bool> _started = _start();
  bool _signedIn = false;
  String? _sentToken;

  Future<bool> _start() async {
    final started = await _push.start();
    if (started) _push.tokens.listen(_send);
    return started;
  }

  /// False when push is not set up in this build.
  Future<bool> start() => _started;

  /// After sign-in, or when the app opens with a user signed in.
  Future<void> register() async {
    _signedIn = true;
    await _quietly(() async {
      if (await _started && await _push.askPermission()) await _sendCurrent();
    });
  }

  /// When the app comes back. Picks up a permission given in the phone's
  /// settings and a registration that failed, without asking the user again.
  Future<void> resume() async {
    if (!_signedIn || _sentToken != null) return;
    await _quietly(() async {
      if (await _started && await _push.hasPermission()) await _sendCurrent();
    });
  }

  /// Before the tokens are cleared at sign-out, so the next user of the phone
  /// does not get this user's alerts.
  Future<void> unregister() async {
    _signedIn = false;
    await _quietly(() async {
      if (!await _started) return;
      final token = _sentToken ?? await _push.token();
      _sentToken = null;
      if (token == null) return;
      // Either of these alone stops the pushes.
      await Future.wait([
        _quietly(() => _repository.unregisterDevice(token)),
        _quietly(_push.deleteToken),
      ]);
    }, limit: _signOutLimit);
  }

  Future<void> _sendCurrent() async {
    final token = await _push.token();
    if (token != null) await _send(token);
  }

  Future<void> _send(String token) async {
    if (!_signedIn) return;
    await _quietly(() async {
      await _repository.registerDevice(
        token: token,
        platform: defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID',
        deviceName: await _deviceName(),
        appVersion: await _appVersion(),
      );
      _sentToken = token;
    });
  }

  Future<void> _quietly(Future<void> Function() action, {Duration? limit}) async {
    try {
      final running = action();
      await (limit == null ? running : running.timeout(limit));
    } catch (error) {
      debugPrint('Push registration: $error');
    }
  }

  /// Shown to the admin who picks the recipients.
  Future<String?> _deviceName() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) return (await DeviceInfoPlugin().iosInfo).modelName;
      final info = await DeviceInfoPlugin().androidInfo;
      return info.model.toLowerCase().startsWith(info.manufacturer.toLowerCase())
          ? info.model
          : '${info.manufacturer} ${info.model}';
    } catch (_) {
      return null;
    }
  }

  Future<String?> _appVersion() async {
    try {
      return (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      return null;
    }
  }
}

/// Must not depend on the sign-in state, which uses this at sign-out.
final pushRegistrationProvider = Provider(
  (ref) => PushRegistration(ref.watch(pushMessagingProvider), NotificationRepository(ref.watch(dioClientProvider))),
);
