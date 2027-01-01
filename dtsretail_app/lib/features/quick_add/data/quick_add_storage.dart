import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/quick_add.dart';

/// What Quick Add remembers on the device, by company and branch.
class QuickAddStorage {
  QuickAddStorage(this._prefs, this._scope);

  final SharedPreferences _prefs;
  final String _scope;

  static const _typeKey = 'quick_add.type';
  String get _pinKey => 'quick_add.pin.$_scope';
  String get _recentKey => 'quick_add.recent.$_scope';

  QuickAddType? readType() => QuickAddType.byName(_prefs.getString(_typeKey));

  Future<void> saveType(QuickAddType type) => _prefs.setString(_typeKey, type.name);

  QuickAddDoc? readPin() => QuickAddDoc.fromJson(_decode(_prefs.getString(_pinKey)));

  Future<void> savePin(QuickAddDoc? pin) =>
      pin == null ? _prefs.remove(_pinKey) : _prefs.setString(_pinKey, jsonEncode(pin.toJson()));

  /// Latest first.
  List<QuickAddDoc> readRecent() {
    final list = _decode(_prefs.getString(_recentKey));
    return [
      if (list is List)
        for (final item in list) ?QuickAddDoc.fromJson(item),
    ];
  }

  Future<void> saveRecent(List<QuickAddDoc> docs) =>
      _prefs.setString(_recentKey, jsonEncode([for (final doc in docs) doc.toJson()]));

  static Object? _decode(String? text) {
    if (text == null) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }
}
