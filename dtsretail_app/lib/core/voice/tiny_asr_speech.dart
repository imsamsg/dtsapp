import 'package:flutter/services.dart';

/// Bridges the opt-in Android recognizer. Native terminal events acknowledge
/// that the recorder has been released.
class TinyAsrSpeech {
  TinyAsrSpeech({
    MethodChannel channel = const MethodChannel('dtsretail/tinyasr'),
  }) : _channel = channel;

  final MethodChannel _channel;
  static int _nextId = 0;
  _TinyAsrSession? _session;

  Future<bool> start({
    required List<String> phrases,
    required void Function(String, bool) onText,
    required void Function(double) onLevel,
    required void Function(String) onError,
    required void Function() onDone,
  }) async {
    if (_session != null) {
      throw StateError('TinyASR capture is already active');
    }
    _channel.setMethodCallHandler(_onEvent);
    final session = _TinyAsrSession(++_nextId, onText, onLevel, onError, onDone);
    _session = session;
    bool? started;
    try {
      started = await _channel.invokeMethod<bool>('start', {
        'id': session.id,
        'phrases': phrases,
      });
    } on MissingPluginException {
      started = false;
    }
    if (started == false) {
      _clearSession();
      return false;
    }
    if (started != true) throw StateError('TinyASR did not confirm capture');

    session.ready = true;
    for (final event in session.pendingEvents) {
      _dispatch(session, event);
    }
    session.pendingEvents.clear();
    return true;
  }

  Future<void> stop() async {
    final session = _session;
    if (session != null) {
      await _channel.invokeMethod<void>('stop', {'id': session.id});
    }
  }

  Future<void> cancel() async {
    final session = _session;
    if (session == null) return;
    session.acceptEvents = false;
    await _channel.invokeMethod<void>('cancel', {'id': session.id});
    _clearSession();
  }

  void _clearSession() {
    _session = null;
    _channel.setMethodCallHandler(null);
  }

  Future<void> _onEvent(MethodCall call) async {
    final session = _session;
    final event = call.arguments;
    if (call.method != 'event' ||
        session == null ||
        !session.acceptEvents ||
        event is! Map<Object?, Object?> ||
        event['id'] != session.id) {
      return;
    }
    if (!session.ready) {
      session.pendingEvents.add(event);
    } else {
      _dispatch(session, event);
    }
  }

  void _dispatch(_TinyAsrSession session, Map<Object?, Object?> event) {
    if (_session != session || !session.acceptEvents) return;
    switch (event['kind']) {
      case 'text':
        final text = event['text'];
        if (text is String && text.trim().isNotEmpty) {
          session.onText(text, event['final'] == true);
        }
      case 'level':
        final level = event['level'];
        if (level is num && level.isFinite) session.onLevel(level.toDouble());
      case 'done':
        _clearSession();
        session.onDone();
      case 'error':
        _clearSession();
        final message = event['message'];
        session.onError(message is String ? message : 'error_tinyasr');
    }
  }
}

class _TinyAsrSession {
  _TinyAsrSession(this.id, this.onText, this.onLevel, this.onError, this.onDone);

  final int id;
  final void Function(String, bool) onText;
  final void Function(double) onLevel;
  final void Function(String) onError;
  final void Function() onDone;
  final pendingEvents = <Map<Object?, Object?>>[];
  bool ready = false;
  bool acceptEvents = true;
}
