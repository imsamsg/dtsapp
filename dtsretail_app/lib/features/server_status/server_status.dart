import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/constants/api_constants.dart';
import '../../core/api/dio_client.dart';

enum ServerState {
  checking('Checking'),
  online('Online'),
  maintenance('Maintenance'),
  unavailable('Offline');

  const ServerState(this.label);
  final String label;

  bool get isDown => this == maintenance || this == unavailable;
}

class ServerStatus {
  const ServerStatus(this.state, {this.title = '', this.message = '', this.checkedAt});

  final ServerState state;

  /// What the back office wrote for the user. Empty while the server works.
  final String title;
  final String message;
  final DateTime? checkedAt;
}

/// Asks the server how it is, whether or not anyone is signed in.
class ServerStatusProbe {
  ServerStatusProbe(this._dio);

  final Dio _dio;

  /// The text for an outage. The admin can change it in the back office, so
  /// the last one received is kept for when the server cannot be asked.
  var _downTitle = 'Service unavailable';
  var _downMessage = 'We cannot reach the server. Check your internet connection. We will keep trying.';

  Future<ServerStatus> check() async {
    final now = DateTime.now();
    try {
      // Reads the database too, so this fails when only the database is down.
      final response = await _dio.get<Object?>('/service-notice');
      final notice = response.data;
      if (notice is! Map) return ServerStatus(ServerState.online, checkedAt: now);
      if (notice['serverDown'] case {'title': final String title, 'message': final String message}) {
        _downTitle = title;
        _downMessage = message;
      }
      if (notice['maintenanceMode'] != true && notice['forcedByServer'] != true) {
        return ServerStatus(ServerState.online, checkedAt: now);
      }
      final back = notice['expectedBack'];
      return ServerStatus(
        ServerState.maintenance,
        title: '${notice['title'] ?? 'Maintenance'}',
        message: ['${notice['message'] ?? ''}', if (back is String && back.isNotEmpty) 'Expected back: $back'].join(' '),
        checkedAt: now,
      );
    } on DioException catch (error) {
      // Any other answer comes from a server that is running.
      if (error.response != null && !isOutage(error)) return ServerStatus(ServerState.online, checkedAt: now);
      return ServerStatus(ServerState.unavailable, title: _downTitle, message: _downMessage, checkedAt: now);
    }
  }

  /// No answer, or one that says the service behind the address is not working.
  static bool isOutage(DioException error) {
    if (error.type == DioExceptionType.cancel) return false;
    final status = error.response?.statusCode;
    return status == null || status >= 500;
  }
}

class ServerStatusNotifier extends StateNotifier<ServerStatus> {
  ServerStatusNotifier(this._probe, Dio api) : super(const ServerStatus(ServerState.checking)) {
    // A page that cannot load finds an outage sooner than the next check.
    api.interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) {
          if (_isWatching && !state.state.isDown && ServerStatusProbe.isOutage(error)) check();
          handler.next(error);
        },
      ),
    );
  }

  static const _whileOnline = Duration(minutes: 1);
  static const _whileDown = Duration(seconds: 10);
  static const _secondTry = Duration(seconds: 3);

  final ServerStatusProbe _probe;
  Timer? _next;
  Future<void>? _running;
  bool _isWatching = false;
  bool _failedOnce = false;

  /// Checks now and then regularly, until [stop].
  void start() {
    _isWatching = true;
    check();
  }

  void stop() {
    _isWatching = false;
    _failedOnce = false;
    _next?.cancel();
  }

  Future<void> check() => _running ??= _check().whenComplete(() => _running = null);

  Future<void> _check() async {
    _next?.cancel();
    final result = await _probe.check();
    if (!mounted) return;
    // One lost request is common on shop Wi-Fi, so an outage takes two.
    final isFirstFailure = result.state == ServerState.unavailable && !state.state.isDown && !_failedOnce;
    _failedOnce = result.state == ServerState.unavailable;
    if (!isFirstFailure) state = result;
    if (!_isWatching) return;
    _next = Timer(
      isFirstFailure
          ? _secondTry
          : result.state.isDown
          ? _whileDown
          : _whileOnline,
      check,
    );
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }
}

/// Apart from the app's own client, whose sign-in handling must not run here.
final serverStatusProbeProvider = Provider(
  (ref) => ServerStatusProbe(
    Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: ApiConstants.connectTimeout,
        receiveTimeout: const Duration(seconds: 10),
      ),
    ),
  ),
);

final serverStatusProvider = StateNotifierProvider<ServerStatusNotifier, ServerStatus>(
  (ref) => ServerStatusNotifier(ref.watch(serverStatusProbeProvider), ref.watch(dioClientProvider)),
);
