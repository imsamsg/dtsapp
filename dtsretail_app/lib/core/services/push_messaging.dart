import 'dart:async';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Push notifications on this phone.
abstract interface class PushMessaging {
  /// False when push is not set up in this build, in which case nothing else
  /// here may be used.
  Future<bool> start();

  /// Asks the user on the first call. The phone then remembers the answer.
  Future<bool> askPermission();

  Future<bool> hasPermission();

  /// Null while the phone has none yet. [tokens] brings it later.
  Future<String?> token();

  Stream<String> get tokens;

  /// Makes this phone's token useless, even to a server that still has it.
  Future<void> deleteToken();

  /// A push came in while the app was open.
  Stream<void> get arrivals;

  /// The data of each notification the user taps, including the one that
  /// opened the app.
  Stream<Map<String, dynamic>> get taps;
}

// The server addresses phones by registration token, not by the newer
// installation id that these calls are deprecated in favour of.
// ignore_for_file: deprecated_member_use

class FirebasePushMessaging implements PushMessaging {
  /// The server names this channel in every push.
  static const _channel = AndroidNotificationChannel(
    'shift_events',
    'Shift alerts',
    description: 'Shift opened and closed on your POS terminals',
    importance: Importance.high,
  );

  final _local = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<Map<String, dynamic>>();
  final _arrivals = StreamController<void>.broadcast();

  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  @override
  Stream<void> get arrivals => _arrivals.stream;

  @override
  Stream<Map<String, dynamic>> get taps => _taps.stream;

  @override
  Stream<String> get tokens => FirebaseMessaging.instance.onTokenRefresh;

  @override
  Future<bool> start() async {
    if (kIsWeb || !(_isAndroid || defaultTargetPlatform == TargetPlatform.iOS)) return false;
    try {
      // Reads google-services.json or GoogleService-Info.plist from the build.
      await Firebase.initializeApp();
    } catch (error) {
      debugPrint('Push notifications are off, Firebase is not set up: $error');
      return false;
    }
    try {
      _isAndroid ? await _showBannersOnAndroid() : await _showBannersOnIPhone();
      FirebaseMessaging.onMessage.listen(_onMessage);
      FirebaseMessaging.onMessageOpenedApp.listen((message) => _taps.add(message.data));
      final opener = await FirebaseMessaging.instance.getInitialMessage();
      if (opener != null) _taps.add(opener.data);
      return true;
    } catch (error) {
      debugPrint('Push notifications could not start: $error');
      return false;
    }
  }

  /// Android shows nothing by itself while the app is open.
  Future<void> _showBannersOnAndroid() async {
    await _local.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
      onDidReceiveNotificationResponse: _onBannerTap,
    );
    await _local
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) _onBannerTap(launch!.notificationResponse);
  }

  Future<void> _showBannersOnIPhone() =>
      FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(alert: true, sound: true);

  void _onMessage(RemoteMessage message) {
    _arrivals.add(null);
    final notification = message.notification;
    if (!_isAndroid || notification == null) return;
    final body = notification.body ?? '';
    unawaited(
      _local.show(
        id: message.messageId.hashCode & 0x7fffffff,
        title: notification.title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(body),
          ),
        ),
        payload: jsonEncode(message.data),
      ),
    );
  }

  void _onBannerTap(NotificationResponse? response) {
    final payload = response?.payload;
    if (payload == null || payload.isEmpty) return;
    _taps.add(jsonDecode(payload) as Map<String, dynamic>);
  }

  @override
  Future<bool> askPermission() async => _allowed(await FirebaseMessaging.instance.requestPermission());

  @override
  Future<bool> hasPermission() async => _allowed(await FirebaseMessaging.instance.getNotificationSettings());

  bool _allowed(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;

  @override
  Future<String?> token() async {
    // An iPhone gets Apple's token first, and Firebase refuses to go on without it.
    if (!_isAndroid && await FirebaseMessaging.instance.getAPNSToken() == null) return null;
    return FirebaseMessaging.instance.getToken();
  }

  @override
  Future<void> deleteToken() => FirebaseMessaging.instance.deleteToken();
}

final pushMessagingProvider = Provider<PushMessaging>((ref) => FirebasePushMessaging());
