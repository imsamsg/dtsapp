import 'package:dio/dio.dart';
import '../../../core/api/api_call_guard.dart';
import '../domain/app_notification.dart';

/// The signed-in user's inbox, and the phones that get their pushes. The server
/// takes the user from the access token.
class NotificationRepository {
  NotificationRepository(this._dio);

  final Dio _dio;

  /// Newest first. The server returns at most 100.
  Future<List<AppNotification>> list({required bool unreadOnly}) => guardApiCall(() async {
    final response = await _dio.get<Object?>(
      '/notifications',
      queryParameters: {'limit': 100, 'unreadOnly': unreadOnly},
    );
    return (response.data as List).cast<Map<String, dynamic>>().map(AppNotification.fromJson).toList();
  });

  Future<int> unreadCount() => guardApiCall(() async {
    final response = await _dio.get<Object?>('/notifications/count');
    return ((response.data as Map)['unread'] as num).toInt();
  });

  Future<void> setRead(int id, {required bool isRead}) =>
      guardApiCall(() => _dio.post<Object?>('/notifications/$id/${isRead ? 'read' : 'unread'}'));

  /// Removes it from the user's list. The server keeps a record, so the same
  /// event never comes back.
  Future<void> delete(int id) => guardApiCall(() => _dio.delete<Object?>('/notifications/$id'));

  /// Empties the user's list.
  Future<void> deleteAll() => guardApiCall(() => _dio.delete<Object?>('/notifications'));

  Future<void> markAllRead() => guardApiCall(() => _dio.post<Object?>('/notifications/read-all'));

  Future<void> registerDevice({
    required String token,
    required String platform,
    String? deviceName,
    String? appVersion,
  }) => guardApiCall(
    () => _dio.post<Object?>(
      '/notifications/devices',
      data: {'token': token, 'platform': platform, 'deviceName': ?deviceName, 'appVersion': ?appVersion},
    ),
  );

  Future<void> unregisterDevice(String token) =>
      guardApiCall(() => _dio.post<Object?>('/notifications/devices/unregister', data: {'token': token}));
}
